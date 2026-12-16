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

    /// Sessão única do app: tempos curtos (em 3G fraco, esperar 60 s é pior do que avisar e
    /// deixar tentar de novo) e cache HTTP maior, que respeita os cabeçalhos de cache da API.
    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 6
        config.urlCache = URLCache(memoryCapacity: 8 * 1024 * 1024, diskCapacity: 64 * 1024 * 1024)
        config.requestCachePolicy = .useProtocolCachePolicy
        return URLSession(configuration: config)
    }()

    /// Pedidos de leitura (GET) são tentados de novo sozinhos quando a rede falha ou o servidor
    /// está sobrecarregado: até 2 vezes, esperando 0,7 s e depois 2 s. Escritas (POST, PUT, DELETE)
    /// nunca são repetidas aqui, para não criar pedido duplicado.
    static let retryDelays: [Duration] = [.milliseconds(700), .seconds(2)]
    private static let retryableStatus: Set<Int> = [408, 429, 500, 502, 503, 504]

    func url(_ path: String, query: [URLQueryItem] = []) -> URL {
        var url = baseURL.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query) }
        return url
    }

    func request(_ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable)? = nil) throws -> URLRequest {
        var request = URLRequest(url: url(path, query: query))
        request.httpMethod = method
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
        let (data, status) = try await Self.perform(request, retrying: method == "GET")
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
        let (body, status) = try await Self.perform(request, retrying: false)
        guard (200..<300).contains(status) else {
            let code = (try? Self.decoder.decode(ErrorBody.self, from: body))?.error ?? "http_\(status)"
            throw APIError.server(status: status, code: code)
        }
    }

    /// Baixa um arquivo da API. 404 = não existe (nil).
    func download(_ path: String) async throws -> Data? {
        var request = try request("GET", path)
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        let (data, status) = try await Self.perform(request, retrying: true)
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

    /// Faz a chamada, traduz erros de rede e repete leituras que falharam por motivo passageiro.
    /// Tarefa cancelada (a pessoa saiu da tela) vira CancellationError, que as telas ignoram.
    static func perform(_ request: URLRequest, retrying: Bool) async throws -> (Data, Int) {
        var attempt = 0
        while true {
            do {
                let (data, response) = try await session.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if retrying, retryableStatus.contains(status), attempt < retryDelays.count {
                    try await Task.sleep(for: retryDelays[attempt])
                    attempt += 1
                    continue
                }
                return (data, status)
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError {
                if error.code == .cancelled || Task.isCancelled { throw CancellationError() }
                let mapped = APIError(error)
                // Sem internet de vez não adianta repetir; conexão que caiu no meio ou lenta, sim.
                if retrying, mapped != .offline, attempt < retryDelays.count {
                    try await Task.sleep(for: retryDelays[attempt])
                    attempt += 1
                    continue
                }
                throw mapped
            } catch {
                throw APIError.network
            }
        }
    }

    struct Empty: Decodable {}
    private struct ErrorBody: Decodable { let error: String }
}

enum APIError: LocalizedError, Equatable {
    /// O aparelho está sem internet.
    case offline
    /// A internet está muito lenta (tempo esgotado).
    case slow
    /// Outra falha de rede (servidor fora do ar, conexão recusada…).
    case network
    case decoding
    case server(status: Int, code: String)
    case notLoggedIn
    case noStore

    var errorDescription: String? {
        switch self {
        case .offline: "Você está sem internet. Confira o Wi-Fi ou os dados móveis."
        case .slow: "A internet está lenta e a resposta demorou. Tente de novo."
        case .network: "Não conseguimos falar com o servidor. Tente de novo em instantes."
        case .decoding: "Resposta inesperada do servidor."
        case .notLoggedIn: "Entre com seu e-mail na aba Conta para pedir."
        case .noStore: "Nenhuma loja entrega nesse endereço agora."
        case .server(_, let code): Self.messages[code] ?? "Erro do servidor (\(code))."
        }
    }

    init(_ error: URLError) {
        switch error.code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .callIsActive:
            self = .offline
        case .timedOut:
            self = .slow
        default:
            self = .network
        }
    }

    /// Falha de conexão (e não um "não" do servidor): a tela pode oferecer "Tentar de novo".
    var isConnectivity: Bool { self == .offline || self == .slow || self == .network }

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
