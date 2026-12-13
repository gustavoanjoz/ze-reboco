import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

/// Login com Google sem SDK: a tela segura do iPhone (ASWebAuthenticationSession) abre a página
/// do Google, que devolve um código; o app troca o código por um `id_token` (OAuth 2 com PKCE,
/// o fluxo recomendado para apps) e manda o token para a API, que confere com o Google.
///
/// O id do cliente iOS não é segredo (vai dentro de todo app). Criado no projeto "Ze Reboco"
/// do Google Cloud, em Google Auth Platform > Clientes.
enum GoogleConfig {
    static let clientID = "1064522491731-lar8d4hij1n51kfrtdplhvqfqamglf72.apps.googleusercontent.com"

    static var isConfigured: Bool { !clientID.isEmpty }

    /// "123-abc.apps.googleusercontent.com" → "com.googleusercontent.apps.123-abc"
    static var redirectScheme: String {
        "com.googleusercontent.apps." + clientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
    }
    static var redirectURI: String { redirectScheme + ":/oauth2redirect" }
}

/// O que o Google diz sobre a pessoa (lido do id_token).
struct GoogleProfile {
    let idToken: String
    let email: String
    let name: String
    let pictureURL: URL?
}

@MainActor
final class GoogleSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    enum GoogleError: LocalizedError {
        case notConfigured, cancelled, failed

        var errorDescription: String? {
            switch self {
            case .notConfigured: "O login com Google ainda não está configurado neste app."
            case .cancelled: nil
            case .failed: "Não deu para entrar com o Google. Tente de novo."
            }
        }
    }

    private var session: ASWebAuthenticationSession?

    func signIn() async throws -> GoogleProfile {
        guard GoogleConfig.isConfigured else { throw GoogleError.notConfigured }
        let verifier = Self.randomURLSafe(64)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded
        let state = Self.randomURLSafe(24)

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: GoogleConfig.clientID),
            URLQueryItem(name: "redirect_uri", value: GoogleConfig.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "prompt", value: "select_account"),
        ]

        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: components.url!, callbackURLScheme: GoogleConfig.redirectScheme) { url, error in
                if let url { continuation.resume(returning: url) }
                else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                    continuation.resume(throwing: GoogleError.cancelled)
                } else {
                    continuation.resume(throwing: GoogleError.failed)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.session = session
            session.start()
        }

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else { throw GoogleError.failed }
        let idToken = try await exchange(code: code, verifier: verifier)
        return try Self.profile(from: idToken)
    }

    /// Troca o código pelo id_token (cliente iOS não tem segredo; o PKCE protege a troca).
    private func exchange(code: String, verifier: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = [
            URLQueryItem(name: "client_id", value: GoogleConfig.clientID),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: verifier),
            URLQueryItem(name: "redirect_uri", value: GoogleConfig.redirectURI),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
        ]
        request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        struct TokenResponse: Decodable { let id_token: String }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let token = try? JSONDecoder().decode(TokenResponse.self, from: data) else { throw GoogleError.failed }
        return token.id_token
    }

    /// Lê nome, e-mail e foto do id_token. A conferência da assinatura é feita pela API.
    private static func profile(from idToken: String) throws -> GoogleProfile {
        let parts = idToken.split(separator: ".")
        guard parts.count == 3, let payload = Data(base64URLEncoded: String(parts[1])),
              let json = try? JSONSerialization.jsonObject(with: payload) as? [String: Any],
              let email = json["email"] as? String else { throw GoogleError.failed }
        // Foto maior que a padrão (s96): troca o sufixo de tamanho por 512 px.
        let picture = (json["picture"] as? String).map { $0.replacingOccurrences(of: "=s96-c", with: "=s512-c") }
        return GoogleProfile(idToken: idToken, email: email, name: json["name"] as? String ?? "",
                             pictureURL: picture.flatMap(URL.init(string:)))
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }

    private static func randomURLSafe(_ count: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return Data(bytes).base64URLEncoded
    }
}

extension Data {
    var base64URLEncoded: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URLEncoded text: String) {
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        self.init(base64Encoded: base64)
    }
}
