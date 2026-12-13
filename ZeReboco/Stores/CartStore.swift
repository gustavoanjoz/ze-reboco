import Foundation
import Observation

struct CartItem: Identifiable, Hashable, Codable {
    var id: String { product.id }
    let product: Product
    var quantity: Int

    var totalCents: Int { product.priceCents * quantity }
}

/// Carrinho, guardado no aparelho para não sumir ao fechar o app.
@Observable
final class CartStore {
    static let maxQuantityPerItem = 99
    private static let storageKey = "cart.items"
    private static let storeKey = "cart.store"

    private(set) var items: [CartItem] {
        didSet { if persists { Persistence.save(items, key: Self.storageKey) } }
    }

    private let persists: Bool

    /// Loja do carrinho (marketplace: um carrinho é sempre de uma loja só).
    private(set) var store: StoreInfo? {
        didSet { if persists { Persistence.save(store, key: Self.storeKey) } }
    }

    /// Taxas da loja da Início, usadas quando o carrinho ainda não tem loja.
    var defaultPricing = DeliveryPricing.sample

    /// Taxas da loja do carrinho.
    var pricing: DeliveryPricing { store?.pricing ?? defaultPricing }

    /// - Parameter persists: `false` em previews, para não mexer nos dados salvos.
    init(persists: Bool = true) {
        self.persists = persists
        items = persists ? (Persistence.load([CartItem].self, key: Self.storageKey) ?? []) : []
        store = persists ? Persistence.load(StoreInfo.self, key: Self.storeKey) : nil
    }

    var count: Int { items.reduce(0) { $0 + $1.quantity } }
    var isEmpty: Bool { items.isEmpty }
    var subtotalCents: Int { items.reduce(0) { $0 + $1.totalCents } }

    var deliveryFeeCents: Int {
        if isEmpty { return 0 }
        if let freeFrom = pricing.freeFromCents, subtotalCents >= freeFrom { return 0 }
        return pricing.feeCents
    }

    var totalCents: Int { subtotalCents + deliveryFeeCents }

    /// Quanto falta para o pedido mínimo da loja (0 se já atingiu).
    var missingForMinimumCents: Int { max(0, pricing.minOrderCents - subtotalCents) }

    /// Quanto falta para o frete grátis (0 se já tem).
    var missingForFreeDeliveryCents: Int {
        guard let freeFrom = pricing.freeFromCents else { return 0 }
        return max(0, freeFrom - subtotalCents)
    }

    func quantity(of product: Product) -> Int {
        items.first { $0.product.id == product.id }?.quantity ?? 0
    }

    /// true quando o carrinho já tem itens de outra loja (é preciso começar um carrinho novo).
    func conflicts(with other: StoreInfo) -> Bool {
        guard !isEmpty, let store else { return false }
        return store.id != other.id
    }

    /// Adiciona um produto da loja `from`. Se o carrinho tinha itens de outra loja, chame
    /// `clear()` antes (depois de perguntar à pessoa).
    func add(_ product: Product, quantity: Int = 1, from source: StoreInfo? = nil) {
        if let source, isEmpty || store == nil { store = source }
        setQuantity(self.quantity(of: product) + quantity, for: product)
    }

    func setQuantity(_ quantity: Int, for product: Product) {
        let quantity = min(quantity, Self.maxQuantityPerItem)
        if let index = items.firstIndex(where: { $0.product.id == product.id }) {
            if quantity <= 0 {
                items.remove(at: index)
                if items.isEmpty { store = nil }
            } else {
                items[index].quantity = quantity
            }
        } else if quantity > 0 {
            items.append(CartItem(product: product, quantity: quantity))
        }
    }

    func remove(atOffsets offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        if items.isEmpty { store = nil }
    }

    func clear() {
        items.removeAll()
        store = nil
    }
}
