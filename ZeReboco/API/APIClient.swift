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

    /// Envia um arquivo (ex.: foto JPEG) como corpo binário.
    func upload(_ method: String, _ path: String, data: Data, contentType: String) async throws {
        var request = try request(method, path)
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        let response: URLResponse
        let body: Data
        do {
            (body, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let code = (try? Self.decoder.decode(ErrorBody.self, from: body))?.error ?? "http_\(status)"
            throw APIError.server(status: status, code: code)
        }
    }

    /// Baixa um arquivo da API. 404 = não existe (nil).
    func download(_ path: String) async throws -> Data? {
        var request = try request("GET", path)
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 { return nil }
        guard (200..<300).contains(status) else { throw APIError.server(status: status, code: "http_\(status)") }
        return data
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
        "invalid_credentials": "E-mail, celular ou senha incorretos.",
        "too_many_requests": "Muitas tentativas. Espere um minuto e tente de novo.",
        "weak_password": "A senha precisa ter de 6 a 128 caracteres.",
        "invalid_identifier": "Digite um e-mail ou um celular com DDD.",
        "invalid_phone": "Celular inválido. Use DDD + número.",
        "phone_in_use": "Esse celular já está em outra conta.",
        "image_too_large": "A foto é grande demais.",
        "unsupported_image": "Formato de foto não aceito.",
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
        "not_delivered": "Só dá para avaliar depois da entrega.",
        "too_early_to_report": "Dá para reportar quando o pedido sair para entrega.",
        "images_disabled": "Envio de fotos ainda não está ligado no servidor.",
        "geocode_failed": "Não achamos esse endereço no mapa. Confira rua, número e cidade.",
    ]
}
