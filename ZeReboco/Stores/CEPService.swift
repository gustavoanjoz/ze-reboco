import Foundation

/// Busca de endereço pelo CEP no ViaCEP (gratuito, sem chave): https://viacep.com.br
enum CEPService {
    struct Result: Decodable {
        let logradouro: String
        let bairro: String
        let localidade: String
        let uf: String
        let erro: Bool?

        private enum CodingKeys: String, CodingKey { case logradouro, bairro, localidade, uf, erro }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            logradouro = (try? c.decode(String.self, forKey: .logradouro)) ?? ""
            bairro = (try? c.decode(String.self, forKey: .bairro)) ?? ""
            localidade = (try? c.decode(String.self, forKey: .localidade)) ?? ""
            uf = (try? c.decode(String.self, forKey: .uf)) ?? ""
            // O ViaCEP manda "erro": true (às vezes como texto "true") quando o CEP não existe.
            erro = (try? c.decode(Bool.self, forKey: .erro)) ?? ((try? c.decode(String.self, forKey: .erro)) == "true" ? true : nil)
        }
    }

    enum LookupError: LocalizedError {
        case invalid, notFound, network

        var errorDescription: String? {
            switch self {
            case .invalid: "O CEP precisa ter 8 números."
            case .notFound: "CEP não encontrado. Confira ou preencha à mão."
            case .network: "Não deu para buscar o CEP agora. Preencha à mão."
            }
        }
    }

    static func digits(_ cep: String) -> String { cep.filter(\.isNumber) }

    static func lookup(_ cep: String) async throws -> Result {
        let digits = digits(cep)
        guard digits.count == 8, let url = URL(string: "https://viacep.com.br/ws/\(digits)/json/") else {
            throw LookupError.invalid
        }
        let result: Result
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            result = try JSONDecoder().decode(Result.self, from: data)
        } catch {
            throw LookupError.network
        }
        if result.erro == true { throw LookupError.notFound }
        return result
    }
}
