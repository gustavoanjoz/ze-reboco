import Foundation
import Observation

/// Regras de entrega da loja atual.
struct DeliveryPricing: Equatable {
    var feeCents: Int
    var freeFromCents: Int?
    var minOrderCents: Int
    var eta: String

    static let sample = DeliveryPricing(feeCents: SampleData.deliveryFeeCents,
                                        freeFromCents: SampleData.freeDeliveryFromCents,
                                        minOrderCents: 0, eta: SampleData.deliveryETA)
}

/// Catálogo mostrado no app: o de teste (offline) ou o da loja mais próxima, vindo da API.
@Observable
@MainActor
final class CatalogStore {
    enum Source: Equatable { case sample, api(storeID: String) }

    private(set) var source: Source = .sample
    private(set) var categories: [Category] = SampleData.categories
    private(set) var products: [Product] = SampleData.products
    private(set) var storeName = SampleData.storeName
    private(set) var pricing = DeliveryPricing.sample
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    /// Nome curto da loja para cards (sem o aviso "(catálogo de teste)").
    var storeDisplayName: String {
        storeName.replacingOccurrences(of: " (catálogo de teste)", with: "")
    }

    var storeID: String? {
        if case .api(let id) = source { return id }
        return nil
    }

    var featured: [Product] {
        switch source {
        case .sample: return products.filter(\.isFeatured)
        case .api:
            // Um produto de cada categoria.
            var seen = Set<String>()
            return products.filter { seen.insert($0.categoryID).inserted }
        }
    }

    var searchSuggestions: [String] {
        source == .sample ? SampleData.searchSuggestions : Array(categories.prefix(6).map(\.name))
    }

    func products(in category: Category) -> [Product] {
        products.filter { $0.categoryID == category.id }
    }

    func category(for product: Product) -> Category? {
        categories.first { $0.id == product.categoryID }
    }

    /// Busca sem diferenciar maiúsculas nem acentos, no nome, descrição e categoria.
    func search(_ query: String) -> [Product] {
        let terms = query.split(whereSeparator: \.isWhitespace).map { Self.fold(String($0)) }
        guard !terms.isEmpty else { return [] }
        return products.filter { product in
            let haystack = Self.fold([product.name, product.detail, category(for: product)?.name ?? ""].joined(separator: " "))
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    private static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }

    func useSample() {
        source = .sample
        categories = SampleData.categories
        products = SampleData.products
        storeName = SampleData.storeName
        pricing = .sample
        errorMessage = nil
    }

    /// Carrega da API a loja mais próxima que entrega no endereço, com suas categorias e produtos.
    /// SUPOSIÇÃO: sem endereço salvo, usa o centro de São Paulo como ponto de busca.
    func loadFromAPI(_ client: APIClient, near address: Address?) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            var lat = -23.5505, lng = -46.6333
            if let address, let located = try? await BackendStore.geocoded(address),
               let la = located.lat, let ln = located.lng {
                lat = la; lng = ln
            }
            let stores: StoresResponse = try await client.send(
                "GET", "v1/stores", query: [URLQueryItem(name: "lat", value: "\(lat)"), URLQueryItem(name: "lng", value: "\(lng)")])
            guard let store = stores.stores.first else { throw APIError.noStore }

            let cats: CategoriesResponse = try await client.send("GET", "v1/categories")
            var apiProducts: [APIProduct] = []
            var offset: Int? = 0
            while let current = offset, apiProducts.count < 300 {
                let page: ProductsResponse = try await client.send(
                    "GET", "v1/stores/\(store.id)/products", query: [URLQueryItem(name: "offset", value: "\(current)")])
                apiProducts += page.products
                offset = page.nextOffset
            }

            let icons = Dictionary(uniqueKeysWithValues: cats.categories.map { ($0.id, Self.filledSymbol($0.icon)) })
            categories = cats.categories
                .filter { c in apiProducts.contains { $0.categoryId == c.id } }
                .map { Category(id: $0.id, name: $0.name, symbol: Self.filledSymbol($0.icon)) }
            products = apiProducts.map { p in
                Product(id: p.id, name: p.name, detail: p.description ?? "", unit: p.unit, priceCents: p.priceCents,
                        categoryID: p.categoryId, symbol: icons[p.categoryId] ?? "shippingbox.fill",
                        imageURLString: p.imageKey.map { client.url("img/\($0)").absoluteString })
            }
            storeName = store.name
            pricing = DeliveryPricing(feeCents: store.deliveryFeeCents, freeFromCents: nil,
                                      minOrderCents: store.minOrderCents, eta: "\(store.etaMinutes) min")
            source = .api(storeID: store.id)
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "Não deu para carregar o catálogo."
        }
    }

    /// A API guarda o nome base do SF Symbol (ex.: "drop"); o app usa a versão preenchida.
    private static func filledSymbol(_ name: String) -> String {
        name.hasSuffix(".fill") ? name : "\(name).fill"
    }
}
