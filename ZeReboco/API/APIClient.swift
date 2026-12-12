import Foundation

/// Cliente da API do backend (Cloudflare Workers), contrato em backend/README.md.
/// JSON em snake_case, preços em centavos, erros como {"error": "codigo"}.
struct APIClient {
    let baseURL: URL
    var token: String?

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    func url(_ path: String, query: [URLQueryItem] = []) -> URL {
        var url = baseURL.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query) }
        return url
    }

    func request(_ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable)? = nil) throws -> URLRequest {
        var request = URLRequest(url: url(path, query: query))
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try Self.encoder.encode(body)
        }
        return request
    }

    func send<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem] = [],
                            body: (any Encodable)? = nil, as type: T.Type = T.self) async throws -> T {
        let request = try request(method, path, query: query, body: body)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let code = (try? Self.decoder.decode(ErrorBody.self, from: data))?.error ?? "http_\(status)"
            throw APIError.server(status: status, code: code)
        }
        if T.self == Empty.self { return Empty() as! T }
        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    /// URL do WebSocket (ws/wss) para uma rota.
    func webSocketRequest(_ path: String) -> URLRequest {
        var components = URLComponents(url: url(path), resolvingAgainstBaseURL: false)!
        components.scheme = components.scheme == "http" ? "ws" : "wss"
        var request = URLRequest(url: components.url!)
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return request
    }

    struct Empty: Decodable {}
    private struct ErrorBody: Decodable { let error: String }
}

enum APIError: LocalizedError, Equatable {
    case network
    case decoding
    case server(status: Int, code: String)
    case notLoggedIn
    case noStore

    var errorDescription: String? {
        switch self {
        case .network: "Sem conexão com o servidor."
        case .decoding: "Resposta inesperada do servidor."
        case .notLoggedIn: "Entre com seu e-mail na aba Conta para pedir."
        case .noStore: "Nenhuma loja entrega nesse endereço agora."
        case .server(_, let code): Self.messages[code] ?? "Erro do servidor (\(code))."
        }
    }

    private static let messages: [String: String] = [
        "invalid_code": "Código incorreto.",
        "code_expired": "Código expirado. Peça outro.",
        "too_many_attempts": "Muitas tentativas. Peça outro código.",
        "store_closed": "A loja está fechada agora.",
        "out_of_range": "A loja não entrega nesse endereço.",
        "out_of_delivery_area": "A loja não entrega nesse endereço.",
        "product_unavailable": "Um dos produtos não está mais à venda.",
        "invalid_transition": "Esse pedido já mudou de status. Atualize a lista.",
        "status_changed_concurrently": "Esse pedido já mudou de status. Atualize a lista.",
        "forbidden": "Sua conta não tem acesso a essa área.",
        "no_store": "Nenhuma loja ligada a esta conta.",
        "missing_cep": "Falta o CEP no endereço. Edite o endereço na aba Conta.",
        "missing_state": "Falta a UF no endereço. Edite o endereço na aba Conta.",
        "missing_district": "Falta o bairro no endereço.",
        "lat_lng_required": "Não achamos esse endereço no mapa. Use \"Usar minha localização\" ou confira o CEP.",
        "out_of_stock": "Um dos produtos acabou no estoque.",
        "below_min_order": "O pedido não atingiu o valor mínimo da loja.",
        "unauthorized": "Sua sessão expirou. Entre de novo na aba Conta.",
        "geocode_failed": "Não achamos esse endereço no mapa. Confira rua, número e cidade.",
    ]
}
