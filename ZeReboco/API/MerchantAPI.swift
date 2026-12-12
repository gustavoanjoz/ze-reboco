import Foundation

// Rotas do lojista (/v1/merchant, backend/README.md). No piloto a própria loja
// aceita, separa, entrega e avança o status de cada pedido.

struct MerchantOrdersResponse: Decodable { let orders: [MerchantOrder] }

/// Pedido como aparece na lista da loja.
struct MerchantOrder: Decodable, Identifiable, Hashable {
    let id: String
    let status: String
    let totalCents: Int
    let paymentMethod: String
    let createdAt: String

    var stage: MerchantStage { MerchantStage(rawValue: status) ?? .unknown }
    var isOpen: Bool { stage.isOpen }
    var shortID: String { String(id.suffix(6)).uppercased() }
    var createdDate: Date? { MerchantDates.parse(createdAt) }
}

/// Detalhe do pedido (GET /v1/orders/:id), que o lojista também pode ler.
struct MerchantOrderDetailResponse: Decodable { let order: MerchantOrderDetail }
struct MerchantOrderDetail: Decodable {
    struct Item: Decodable, Identifiable {
        let productId: String
        let name: String
        let unit: String
        let unitPriceCents: Int
        let qty: Int
        var id: String { productId }
    }
    struct Address: Decodable {
        let label: String?
        let street: String
        let number: String
        let complement: String?
        let district: String
        let city: String
        let state: String
        let cep: String
    }
    let id: String
    let status: String
    let deliveryAddress: Address
    let subtotalCents: Int
    let deliveryFeeCents: Int
    let totalCents: Int
    let paymentMethod: String
    let changeForCents: Int?
    let notes: String?
    let items: [Item]
}

struct MerchantStatusBody: Encodable { let status: String }
struct MerchantStoreBody: Encodable { let isOpen: Bool }

/// Etapas do pedido do ponto de vista da loja, com a próxima ação de cada uma.
enum MerchantStage: String, CaseIterable {
    case placed, accepted, preparing
    case outForDelivery = "out_for_delivery"
    case delivered, canceled, rejected
    case unknown

    var title: String {
        switch self {
        case .placed: "Novo pedido"
        case .accepted: "Aceito"
        case .preparing: "Separando"
        case .outForDelivery: "Saiu para entrega"
        case .delivered: "Entregue"
        case .canceled: "Cancelado"
        case .rejected: "Recusado"
        case .unknown: "Status desconhecido"
        }
    }

    var symbol: String {
        switch self {
        case .placed: "bell.badge.fill"
        case .accepted: "checkmark.circle.fill"
        case .preparing: "shippingbox.fill"
        case .outForDelivery: "bicycle"
        case .delivered: "house.fill"
        case .canceled, .rejected: "xmark.circle.fill"
        case .unknown: "questionmark.circle"
        }
    }

    var isOpen: Bool { [.placed, .accepted, .preparing, .outForDelivery].contains(self) }

    /// Próximo passo normal (botão principal).
    var next: (stage: MerchantStage, label: String)? {
        switch self {
        case .placed: (.accepted, "Aceitar pedido")
        case .accepted: (.preparing, "Começar a separar")
        case .preparing: (.outForDelivery, "Saiu para entrega")
        case .outForDelivery: (.delivered, "Marcar como entregue")
        default: nil
        }
    }

    /// Saída para interromper o pedido, quando a API permite.
    var stop: (stage: MerchantStage, label: String)? {
        switch self {
        case .placed: (.rejected, "Recusar pedido")
        case .accepted, .preparing: (.canceled, "Cancelar pedido")
        default: nil
        }
    }
}

enum MerchantDates {
    private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let plain = ISO8601DateFormatter()

    static func parse(_ string: String) -> Date? {
        withFraction.date(from: string) ?? plain.date(from: string)
    }
}

extension PaymentMethod {
    init?(apiValue: String) {
        switch apiValue {
        case "pix_on_delivery": self = .pix
        case "card_on_delivery": self = .card
        case "cash": self = .cash
        default: return nil
        }
    }
}

extension BackendStore {
    func merchantOrders() async throws -> [MerchantOrder] {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        let response: MerchantOrdersResponse = try await client.send("GET", "v1/merchant/orders")
        return response.orders
    }

    func merchantOrderDetail(id: String) async throws -> MerchantOrderDetail {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        let response: MerchantOrderDetailResponse = try await client.send("GET", "v1/orders/\(id)")
        return response.order
    }

    func merchantSetStatus(orderID: String, to stage: MerchantStage) async throws {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        _ = try await client.send("POST", "v1/merchant/orders/\(orderID)/status",
                                  body: MerchantStatusBody(status: stage.rawValue), as: APIClient.Empty.self)
    }

    func merchantSetStoreOpen(_ isOpen: Bool) async throws {
        guard let client, isLoggedIn else { throw APIError.notLoggedIn }
        _ = try await client.send("PATCH", "v1/merchant/store", body: MerchantStoreBody(isOpen: isOpen),
                                  as: APIClient.Empty.self)
    }
}
