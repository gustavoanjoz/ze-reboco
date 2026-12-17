import Foundation

// Formatos de resposta e de envio da API /v1 (backend/README.md).

struct CategoriesResponse: Decodable { let categories: [APICategory] }
struct APICategory: Decodable { let id: String; let name: String; let icon: String }

struct StoresResponse: Decodable { let stores: [APIStore]; let nextOffset: Int? }
struct APIStore: Decodable {
    let id: String
    let name: String
    let minOrderCents: Int
    let deliveryFeeCents: Int
    let etaMinutes: Int
    let isOpen: Bool
    let distanceKm: Double?
    // Campos da lista de lojas (marketplace). Opcionais para aceitar versões antigas da API.
    let district: String?
    let city: String?
    let deliversHere: Bool?
    let freeDeliveryOverCents: Int?
    let brandColor: String?
    /// Foto/logo da loja: chave no armazenamento da API (servida em /img/<chave>) ou URL completa.
    let logoKey: String?
    let logoUrl: String?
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
    /// Foto por URL completa (ex.: CDN da loja), enquanto não há R2.
    let imageUrl: String?
}

struct EmailStartBody: Encodable { let email: String }
struct LookupBody: Encodable { let identifier: String }
struct LookupResponse: Decodable { let exists: Bool; let hasPassword: Bool? }
struct PasswordLoginBody: Encodable { let identifier: String; let password: String }
struct GoogleLoginBody: Encodable { let idToken: String }
struct PasswordSetBody: Encodable { let password: String; let name: String; let phone: String? }
struct EmailStartResponse: Decodable { let sent: Bool; let devCode: String? }
struct EmailVerifyBody: Encodable { let email: String; let code: String }
struct SessionResponse: Decodable { let token: String }

struct MeResponse: Decodable { let user: APIUser }
struct APIUser: Decodable { let id: String; let name: String?; let email: String?; let phone: String?; let role: String?; let hasAvatar: Bool? }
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
    var substitutionPolicy: String? = nil
}
struct OrderCreatedResponse: Decodable {
    let id: String
    let status: String
    let subtotalCents: Int
    let deliveryFeeCents: Int
    let totalCents: Int
    let promisedAt: String?
    let vehicle: String?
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

// MARK: Prazo e confiança (cotação, avaliação, problemas)

/// POST /v1/orders/quote
struct QuoteBody: Encodable, Equatable {
    let storeId: String
    let addressId: String
    let items: [OrderBody.Item]
}
struct QuoteResponse: Decodable { let quote: APIQuote }
struct APIQuote: Decodable, Equatable {
    let subtotalCents: Int
    let deliveryFeeCents: Int
    let totalCents: Int
    let vehicle: String?
    let etaMinutes: Int?
    let promisedAt: String?
    let missingForFreeDeliveryCents: Int?
    let problems: [String]

    var promisedDate: Date? { DeliveryTime.parse(promisedAt) }
    var deliveryVehicle: DeliveryVehicle? { vehicle.flatMap(DeliveryVehicle.init(rawValue:)) }
}

extension OrderBody.Item: Equatable {}

/// POST /v1/orders/:id/review
struct ReviewBody: Encodable { let rating: Int; let comment: String? }
/// POST /v1/orders/:id/issues
struct IssueBody: Encodable { let kind: String; let productId: String?; let description: String? }

/// GET /v1/orders: últimos 30 pedidos da conta (usado para conferir se um pedido chegou).
struct OrdersListResponse: Decodable { let orders: [APIOrderSummary] }
struct APIOrderSummary: Decodable {
    let id: String
    let storeId: String
    let status: String
    let createdAt: String
}

/// GET /v1/orders/:id com o que o app precisa para montar o pedido recuperado.
struct OrderDetailResponse: Decodable { let order: APIOrderDetail }
struct APIOrderDetail: Decodable {
    let id: String
    let status: String
    let deliveryFeeCents: Int?
    let promisedAt: String?
    let vehicle: String?
    let items: [Item]
    struct Item: Decodable { let productId: String; let qty: Int }
}
