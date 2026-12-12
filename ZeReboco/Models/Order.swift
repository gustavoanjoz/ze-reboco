import Foundation

/// Formas de pagamento na entrega. Os valores batem com `payment_method` da API /v1.
enum PaymentMethod: String, CaseIterable, Identifiable, Codable {
    case pix
    case card
    case cash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pix: "Pix"
        case .card: "Cartão na entrega"
        case .cash: "Dinheiro"
        }
    }

    var symbol: String {
        switch self {
        case .pix: "qrcode"
        case .card: "creditcard"
        case .cash: "banknote"
        }
    }
}

enum OrderStatus: Int, CaseIterable, Comparable, Codable {
    case received, preparing, onTheWay, delivered, canceled

    /// Etapas mostradas na linha do tempo (cancelado fica de fora).
    static let steps: [OrderStatus] = [.received, .preparing, .onTheWay, .delivered]

    var isFinished: Bool { self == .delivered || self == .canceled }

    var title: String {
        switch self {
        case .received: "Pedido recebido"
        case .preparing: "Separando os itens"
        case .onTheWay: "Saiu para entrega"
        case .delivered: "Entregue"
        case .canceled: "Cancelado"
        }
    }

    var symbol: String {
        switch self {
        case .received: "checkmark.circle.fill"
        case .preparing: "shippingbox.fill"
        case .onTheWay: "bicycle"
        case .delivered: "house.fill"
        case .canceled: "xmark.circle.fill"
        }
    }

    static func < (lhs: OrderStatus, rhs: OrderStatus) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct Order: Identifiable, Hashable, Codable {
    let id: UUID
    let number: Int
    let createdAt: Date
    let items: [CartItem]
    let address: String
    let notes: String
    let payment: PaymentMethod
    let changeForCents: Int?
    let deliveryFeeCents: Int
    var status: OrderStatus
    /// Id do pedido no servidor; nil = pedido simulado (modo offline).
    var remoteID: String?
    var storeName: String?
    /// "Chega até": prazo prometido no momento do pedido (servidor ou estimativa offline).
    var promisedAt: Date?
    var substitution: SubstitutionPolicy?
    var vehicle: DeliveryVehicle?
    /// Nota de 1 a 5 dada pelo cliente depois da entrega.
    var rating: Int?
    /// Problemas já reportados neste pedido.
    var reportedIssues: [IssueKind]?

    var subtotalCents: Int { items.reduce(0) { $0 + $1.totalCents } }
    var totalCents: Int { subtotalCents + deliveryFeeCents }
    var itemCount: Int { items.reduce(0) { $0 + $1.quantity } }
}
