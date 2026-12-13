import CoreLocation
import Foundation
import Observation

/// Conexão com o backend: URL do servidor, login por código no e-mail e sincronização de endereços.
/// Sem URL configurada, o app funciona offline com o catálogo de teste.
@Observable
@MainActor
final class BackendStore {
    private static let urlKey = "backend.baseURL"
    private static let emailKey = "backend.email"
    private static let roleKey = "backend.role"
    private static let tokenAccount = "token"

    /// Ex.: https://ze-reboco-api.<conta>.workers.dev. Vazio = modo offline.
    var baseURLString: String {
        didSet { UserDefaults.standard.set(baseURLString, forKey: Self.urlKey) }
    }
    private(set) var token: String? {
        didSet { Keychain.save(token, account: Self.tokenAccount) }
    }
    private(set) var email: String? {
        didSet { UserDefaults.standard.set(email, forKey: Self.emailKey) }
    }

    /// Papel da conta no servidor: customer, merchant, courier ou admin.
    private(set) var role: String? {
        didSet { UserDefaults.standard.set(role, forKey: Self.roleKey) }
    }

    /// Lojista (ou admin) vê a área "Minha loja" na aba Conta.
    var isMerchant: Bool { isLoggedIn && (role == "merchant" || role == "admin") }

    init() {
        baseURLString = UserDefaults.standard.string(forKey: Self.urlKey) ?? ""
        email = UserDefaults.standard.string(forKey: Self.emailKey)
        role = UserDefaults.standard.string(forKey: Self.roleKey)
        token = Keychain.load(account: Self.tokenAccount)
    }

    var baseURL: URL? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme, ["http", "https"].contains(scheme) else { return nil }
        return url
    }

    var isOnline: Bool { baseURL != nil }
    var isLoggedIn: Bool { token != nil }

    /// Cliente para a API, já com o token quando houver login.
    var client: APIClient? {
        baseURL.map { APIClient(baseURL: $0, token: token) }
    }

    func testConnection() async throws -> Int {
        guard let client else { throw APIError.network }
        let response: CategoriesResponse = try await client.send("GET", "v1/categories")
        return response.categories.count
    }

    // MARK: Login por código no e-mail

    /// Pede o código. Em desenvolvimento o servidor devolve o código na resposta (`dev_code`).
    func startLogin(email: String) async throws -> String? {
        guard let client else { throw APIError.network }
        let response: EmailStartResponse = try await client.send("POST", "v1/auth/email/start",
                                                                 body: EmailStartBody(email: email))
        return response.devCode
    }

    func verify(email: String, code: String) async throws {
        guard let client else { throw APIError.network }
        let response: SessionResponse = try await client.send("POST", "v1/auth/email/verify",
                                                              body: EmailVerifyBody(email: email, code: code))
        self.email = email
        token = response.token
        await refreshMe()
    }

    /// Lê o perfil do servidor (para saber o papel da conta). Sessão vencida faz logout.
    func refreshMe() async {
        guard let client, isLoggedIn else { return }
        do {
            let me: MeResponse = try await client.send("GET", "v1/me")
            role = me.user.role
            if let serverEmail = me.user.email, !serverEmail.isEmpty { email = serverEmail }
            serverUser = me.user
            hasRemoteAvatar = me.user.hasAvatar ?? false
        } catch APIError.server(status: 401, _) {
            token = nil
            role = nil
        } catch {}
    }

    /// Último perfil lido de GET /v1/me (nome, e-mail, celular).
    private(set) var serverUser: APIUser?

    // MARK: Login "Continuar com" (e-mail ou celular e senha)

    /// O servidor diz se já existe conta com senha para esse e-mail ou celular (só números).
    /// Conta antiga, criada só com o código do e-mail, conta como "sem senha": segue pelo cadastro,
    /// que confirma o e-mail e grava a senha.
    func lookup(identifier: String) async throws -> Bool {
        guard let client else { throw APIError.network }
        let response: LookupResponse = try await client.send("POST", "v1/auth/lookup", body: LookupBody(identifier: identifier))
        return response.exists && (response.hasPassword ?? true)
    }

    func passwordLogin(identifier: String, password: String) async throws {
        guard let client else { throw APIError.network }
        let response: SessionResponse = try await client.send(
            "POST", "v1/auth/password/login", body: PasswordLoginBody(identifier: identifier, password: password))
        token = response.token
        await refreshMe()
    }

    /// Login com Google: a API confere o id_token com o Google (aud = id do cliente iOS),
    /// cria a conta pelo e-mail se ainda não existir e devolve a sessão.
    func googleLogin(idToken: String) async throws {
        guard let client else { throw APIError.network }
        let response: SessionResponse = try await client.send(
            "POST", "v1/auth/google", body: GoogleLoginBody(idToken: idToken))
        token = response.token
        await refreshMe()
    }

    /// Define a senha (e nome/celular) da conta com sessão aberta: fim do cadastro.
    func setPassword(_ password: String, name: String, phone: String?) async throws {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        _ = try await client.send("POST", "v1/auth/password/set",
                                  body: PasswordSetBody(password: password, name: name, phone: phone),
                                  as: APIClient.Empty.self)
        await refreshMe()
    }

    /// A conta no servidor já tem foto de perfil (GET /v1/me → has_avatar).
    private(set) var hasRemoteAvatar = false

    /// Foto de perfil na nuvem (D1). Só com sessão na API.
    func uploadAvatar(_ jpeg: Data) async throws {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        try await client.upload("PUT", "v1/me/avatar", data: jpeg, contentType: "image/jpeg")
        hasRemoteAvatar = true
    }

    func downloadAvatar() async -> Data? {
        guard let client, isLoggedIn else { return nil }
        return try? await client.download("v1/me/avatar")
    }

    func deleteAvatar() async {
        guard let client, isLoggedIn else { return }
        _ = try? await client.send("DELETE", "v1/me/avatar", as: APIClient.Empty.self)
        hasRemoteAvatar = false
    }

    func logout() async {
        if let client, token != nil {
            _ = try? await client.send("POST", "v1/auth/logout", as: APIClient.Empty.self)
        }
        token = nil
        role = nil
    }

    /// Envia nome e celular do perfil local para o servidor.
    func syncProfile(_ profile: Profile) async {
        guard let client, isLoggedIn else { return }
        _ = try? await client.send("PATCH", "v1/me", body: MePatchBody(name: profile.name, phone: profile.phone),
                                   as: MeResponse.self)
    }

    // MARK: Endereços

    /// Garante que o endereço existe no servidor (com latitude e longitude) e devolve a versão atualizada.
    func ensureRemote(_ address: Address) async throws -> Address {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        if address.remoteID != nil { return address }
        var address = try await Self.geocoded(address)
        let body = AddressBody(label: address.label, street: address.street, number: address.number,
                               complement: address.complement.isEmpty ? nil : address.complement,
                               district: address.neighborhood, city: address.city, state: address.state,
                               cep: CEPService.digits(address.cep), lat: address.lat ?? 0, lng: address.lng ?? 0,
                               reference: address.reference.isEmpty ? nil : address.reference,
                               recipientName: address.recipientName.isEmpty ? nil : address.recipientName,
                               recipientPhone: address.recipientPhone.isEmpty ? nil : address.recipientPhone,
                               placeType: address.placeType.rawValue)
        let created: IDResponse = try await client.send("POST", "v1/me/addresses", body: body)
        address.remoteID = created.id
        return address
    }

    /// Preenche latitude e longitude pelo próprio iPhone (gratuito, sem chave).
    static func geocoded(_ address: Address) async throws -> Address {
        if address.lat != nil, address.lng != nil { return address }
        var address = address
        let query = [address.street, address.number, address.neighborhood, address.city, address.state, "Brasil"]
            .filter { !$0.isEmpty }.joined(separator: ", ")
        let placemarks = try? await CLGeocoder().geocodeAddressString(query)
        guard let location = placemarks?.first?.location else { throw APIError.server(status: 0, code: "geocode_failed") }
        address.lat = location.coordinate.latitude
        address.lng = location.coordinate.longitude
        return address
    }
}
