import Foundation

// Formatos de resposta e de envio da API /v1 (backend/README.md).

struct CategoriesResponse: Decodable { let categories: [APICategory] }
struct APICategory: Decodable { let id: String; let name: String; let icon: String }

struct StoresResponse: Decodable { let stores: [APIStore] }
struct APIStore: Decodable {
    let id: String
    let name: String
    let minOrderCents: Int
    let deliveryFeeCents: Int
    let etaMinutes: Int
    let isOpen: Bool
    let distanceKm: Double?
}

struct ProductsResponse: Decodable {
    let products: [APIProduct]
    let nextOffset: Int?
}
struct APIProduct: Decodable {
    let id: String
    let categoryId: String
    let name: String
    let description: String?
    let brand: String?
    let unit: String
    let priceCents: Int
    let stockQty: Int?
    let imageKey: String?
}

struct EmailStartBody: Encodable { let email: String }
struct EmailStartResponse: Decodable { let sent: Bool; let devCode: String? }
struct EmailVerifyBody: Encodable { let email: String; let code: String }
struct SessionResponse: Decodable { let token: String }

struct MeResponse: Decodable { let user: APIUser }
struct APIUser: Decodable { let id: String; let name: String?; let email: String?; let phone: String?; let role: String? }
struct MePatchBody: Encodable { let name: String; let phone: String }

struct AddressBody: Encodable {
    let label: String
    let street: String
    let number: String
    let complement: String?
    let district: String
    let city: String
    let state: String
    let cep: String
    let lat: Double
    let lng: Double
    let reference: String?
    let recipientName: String?
    let recipientPhone: String?
    let placeType: String
}
struct IDResponse: Decodable { let id: String }

struct OrderBody: Encodable {
    struct Item: Encodable { let productId: String; let qty: Int }
    let storeId: String
    let addressId: String
    let paymentMethod: String
    let items: [Item]
    let changeForCents: Int?
    let notes: String?
}
struct OrderCreatedResponse: Decodable {
    let id: String
    let status: String
    let subtotalCents: Int
    let deliveryFeeCents: Int
    let totalCents: Int
}

struct OrderStatusResponse: Decodable { let order: APIOrderStatus }
struct APIOrderStatus: Decodable { let id: String; let status: String }

/// Mensagem do WebSocket /v1/orders/:id/live.
struct LiveStatusMessage: Decodable { let orderId: String; let status: String }

extension PaymentMethod {
    /// Valor de `payment_method` na API.
    var apiValue: String {
        switch self {
        case .pix: "pix_on_delivery"
        case .card: "card_on_delivery"
        case .cash: "cash"
        }
    }
}

extension OrderStatus {
    /// Converte o status da API para as etapas do app.
    init?(apiValue: String) {
        switch apiValue {
        case "placed": self = .received
        case "accepted", "preparing": self = .preparing
        case "out_for_delivery": self = .onTheWay
        case "delivered": self = .delivered
        case "canceled", "rejected": self = .canceled
        default: return nil
        }
    }
}
