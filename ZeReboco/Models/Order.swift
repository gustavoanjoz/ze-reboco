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
    case received, preparing, onTheWay, delivered

    var title: String {
        switch self {
        case .received: "Pedido recebido"
        case .preparing: "Separando os itens"
        case .onTheWay: "Saiu para entrega"
        case .delivered: "Entregue"
        }
    }

    var symbol: String {
        switch self {
        case .received: "checkmark.circle.fill"
        case .preparing: "shippingbox.fill"
        case .onTheWay: "bicycle"
        case .delivered: "house.fill"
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

    var subtotalCents: Int { items.reduce(0) { $0 + $1.totalCents } }
    var totalCents: Int { subtotalCents + deliveryFeeCents }
    var itemCount: Int { items.reduce(0) { $0 + $1.quantity } }
}
