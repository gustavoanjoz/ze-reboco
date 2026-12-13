import Foundation

/// ⚠️ SÓ PARA TESTE. Login fixo pedido pelo Gustavo enquanto não há login com senha no servidor.
/// O repositório é público: qualquer um vê este usuário e senha. Para remover, apague este arquivo
/// e a linha que usa `TestCredentials` em AuthStore.login(identifier:password:).
enum TestCredentials {
    static let user = "admin"
    static let password = "123456"
    /// Com o servidor em modo de teste, o admin entra na API com este e-mail (código automático).
    static let serverEmail = "admin@example.com"

    static func matches(identifier: String, password: String) -> Bool {
        identifier.trimmingCharacters(in: .whitespaces).lowercased() == user && password == self.password
    }
}
