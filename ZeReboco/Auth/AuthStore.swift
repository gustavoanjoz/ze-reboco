import CryptoKit
import Foundation
import Observation

/// Contas e sessão do app (lote de login).
///
/// SUPOSIÇÃO: o servidor ainda não tem login com senha, só código por e-mail. Por isso as contas
/// com senha ficam no próprio iPhone (Keychain, senha com hash e sal) e, quando há e-mail e o
/// servidor está em modo de teste, o app também abre a sessão na API por baixo dos panos.
@Observable
@MainActor
final class AuthStore {
    struct Session: Codable, Equatable {
        var name: String
        var email: String
        var phone: String
        var isTestAdmin = false

        /// "admin", e-mail ou celular formatado, para mostrar na Conta.
        var contact: String {
            if isTestAdmin { return TestCredentials.user }
            return email.isEmpty ? Contact.formatPhone(phone) : email
        }
    }

    private struct StoredAccount: Codable {
        var name: String
        var email: String
        var phone: String
        var salt: String
        var passwordHash: String
    }

    enum AuthError: LocalizedError {
        case invalidIdentifier, wrongPassword, accountExists, weakPassword

        var errorDescription: String? {
            switch self {
            case .invalidIdentifier: "Digite um e-mail ou um celular com DDD."
            case .wrongPassword: "E-mail, celular ou senha incorretos."
            case .accountExists: "Já existe uma conta com esse e-mail ou celular. Entre com a senha."
            case .weakPassword: "A senha precisa ter pelo menos 6 caracteres."
            }
        }
    }

    private static let sessionKey = "auth.session"
    private static let accountsKey = "auth.accounts"

    private(set) var session: Session? {
        didSet { Persistence.save(session, key: Self.sessionKey) }
    }

    var isSignedIn: Bool { session != nil }

    private var accounts: [StoredAccount] {
        get {
            guard let json = Keychain.load(account: Self.accountsKey), let data = json.data(using: .utf8) else { return [] }
            return (try? JSONDecoder().decode([StoredAccount].self, from: data)) ?? []
        }
        set {
            let data = try? JSONEncoder().encode(newValue)
            Keychain.save(data.flatMap { String(data: $0, encoding: .utf8) }, account: Self.accountsKey)
        }
    }

    init() {
        session = Persistence.load(Session?.self, key: Self.sessionKey) ?? nil
    }

    func accountExists(for identifier: String) -> Bool {
        guard let contact = Contact(identifier) else { return false }
        return account(matching: contact) != nil
    }

    /// Entrar com e-mail ou celular e senha.
    @discardableResult
    func login(identifier: String, password: String) throws -> Session {
        if TestCredentials.matches(identifier: identifier, password: password) {
            let session = Session(name: "Administrador (teste)", email: TestCredentials.serverEmail, phone: "", isTestAdmin: true)
            self.session = session
            return session
        }
        guard let contact = Contact(identifier) else { throw AuthError.invalidIdentifier }
        guard let stored = account(matching: contact),
              Self.hash(password, salt: stored.salt) == stored.passwordHash else { throw AuthError.wrongPassword }
        let session = Session(name: stored.name, email: stored.email, phone: stored.phone)
        self.session = session
        return session
    }

    /// Cria a conta (depois de confirmar o código) e já entra.
    @discardableResult
    func register(name: String, email: String, phone: String, password: String) throws -> Session {
        guard password.count >= 6 else { throw AuthError.weakPassword }
        let email = email.trimmingCharacters(in: .whitespaces).lowercased()
        let phone = Contact.digits(phone)
        if (!email.isEmpty && account(matching: .email(email)) != nil)
            || (!phone.isEmpty && account(matching: .phone(phone)) != nil) {
            throw AuthError.accountExists
        }
        let salt = UUID().uuidString
        var list = accounts
        list.append(StoredAccount(name: name, email: email, phone: phone, salt: salt,
                                  passwordHash: Self.hash(password, salt: salt)))
        accounts = list
        let session = Session(name: name, email: email, phone: phone)
        self.session = session
        return session
    }

    /// Sessão de uma conta do servidor (login por senha na API ou cadastro concluído lá).
    @discardableResult
    func adoptServer(name: String, email: String, phone: String) -> Session {
        let session = Session(name: name, email: email, phone: Contact.digits(phone))
        self.session = session
        return session
    }

    func logout() {
        session = nil
    }

    private func account(matching contact: Contact) -> StoredAccount? {
        accounts.first { stored in
            switch contact {
            case .email(let email): stored.email == email
            case .phone(let phone): stored.phone == phone
            }
        }
    }

    private static func hash(_ password: String, salt: String) -> String {
        SHA256.hash(data: Data((salt + password).utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// O que a pessoa digitou no campo "E-mail ou celular".
enum Contact: Equatable {
    case email(String)
    case phone(String)

    init?(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.contains("@") {
            let parts = text.lowercased().split(separator: "@")
            guard parts.count == 2, parts[1].contains("."), !parts[0].isEmpty else { return nil }
            self = .email(text.lowercased())
        } else {
            let digits = Self.digits(text)
            guard digits.count == 10 || digits.count == 11 else { return nil }
            self = .phone(digits)
        }
    }

    var isEmail: Bool { if case .email = self { true } else { false } }

    /// Como o servidor espera: e-mail em minúsculas ou celular só com números.
    var serverIdentifier: String {
        switch self {
        case .email(let email): email
        case .phone(let phone): phone
        }
    }

    /// Só os números, sem o +55 do Brasil.
    static func digits(_ text: String) -> String {
        var digits = text.filter(\.isNumber)
        if digits.count > 11, digits.hasPrefix("55") { digits.removeFirst(2) }
        return digits
    }

    /// "11987654321" → "(11) 98765-4321"
    static func formatPhone(_ raw: String) -> String {
        let d = Array(digits(raw))
        guard d.count == 10 || d.count == 11 else { return raw }
        let ddd = String(d[0..<2])
        let split = d.count == 11 ? 7 : 6
        return "(\(ddd)) \(String(d[2..<split]))-\(String(d[split...]))"
    }
}

extension BackendStore {
    /// Abre a sessão na API sem pedir o código à pessoa. Só funciona com o servidor em modo de
    /// teste, que devolve o código na resposta (`dev_code`). Em produção não faz nada.
    func silentTestLogin(email: String) async {
        guard isOnline, !email.isEmpty, !isLoggedIn || self.email != email else { return }
        guard let code = try? await startLogin(email: email) else { return }
        try? await verify(email: email, code: code)
    }
}
