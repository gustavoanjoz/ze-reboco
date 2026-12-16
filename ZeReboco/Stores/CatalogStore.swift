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
    /// Todas as categorias da API (as da Início são só as que a loja próxima tem).
    private(set) var allCategories: [Category] = SampleData.categories
    private(set) var products: [Product] = SampleData.products
    private(set) var storeName = SampleData.storeName
    private(set) var pricing = DeliveryPricing.sample
    private(set) var isLoading = false
    /// Loja do catálogo da Início (a mais próxima que entrega no endereço).
    private(set) var store: StoreInfo = .sample
    /// Lojas já vistas (Início, lista, tela de loja), por id. Usado para saber de que loja é um produto.
    private(set) var knownStores: [String: StoreInfo] = [StoreInfo.sample.id: .sample]
    /// "Lojas perto de você": todas as lojas por distância, carregadas aos poucos (20 por vez).
    private(set) var nearby: [StoreInfo] = [.sample]
    private(set) var nearbyNextOffset: Int?
    private(set) var isLoadingNearby = false
    /// Ponto usado na última busca de lojas (endereço escolhido ou centro de SP).
    private(set) var point: (lat: Double, lng: Double) = (-23.5505, -46.6333)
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

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }

    func useSample() {
        source = .sample
        categories = SampleData.categories
        allCategories = SampleData.categories
        products = SampleData.products.map { var p = $0; p.storeID = StoreInfo.sample.id; p.storeName = StoreInfo.sample.name; return p }
        storeName = SampleData.storeName
        pricing = .sample
        store = .sample
        knownStores = [StoreInfo.sample.id: .sample]
        nearby = [.sample]
        nearbyNextOffset = nil
        errorMessage = nil
    }

    /// A loja de um produto (a da Início quando o produto não diz).
    func storeInfo(for product: Product) -> StoreInfo {
        product.storeID.flatMap { knownStores[$0] } ?? store
    }

    func remember(_ stores: [StoreInfo]) {
        for s in stores { knownStores[s.id] = s }
    }

    /// Converte um produto da API para o modelo do app, marcando a loja.
    func product(from p: APIProduct, store: StoreInfo, client: APIClient) -> Product {
        let symbol = allCategories.first { $0.id == p.categoryId }?.symbol ?? "shippingbox.fill"
        return Product(id: p.id, name: p.name, detail: p.description ?? "", unit: p.unit, priceCents: p.priceCents,
                       categoryID: p.categoryId, symbol: symbol,
                       imageURLString: p.imageUrl ?? p.imageKey.map { client.url("img/\($0)").absoluteString },
                       storeID: store.id, storeName: store.name)
    }

    /// Recomeça a lista "Lojas perto de você" a partir do ponto atual.
    func resetNearby(_ client: APIClient) async {
        nearby = []
        nearbyNextOffset = 0
        await loadMoreNearby(client)
    }

    /// Próxima página de lojas (chamado quando a pessoa chega ao fim da lista).
    func loadMoreNearby(_ client: APIClient) async {
        guard let offset = nearbyNextOffset, !isLoadingNearby else { return }
        isLoadingNearby = true
        defer { isLoadingNearby = false }
        do {
            let page: StoresResponse = try await client.send("GET", "v1/stores", query: [
                URLQueryItem(name: "lat", value: "\(point.lat)"), URLQueryItem(name: "lng", value: "\(point.lng)"),
                URLQueryItem(name: "scope", value: "all"), URLQueryItem(name: "offset", value: "\(offset)"),
                URLQueryItem(name: "limit", value: "20"),
            ])
            let stores = page.stores.map(StoreInfo.init(api:))
            remember(stores)
            let seen = Set(nearby.map(\.id))
            nearby += stores.filter { !seen.contains($0.id) }
            nearbyNextOffset = page.nextOffset
        } catch {
            nearbyNextOffset = nil
        }
    }

    /// Carrega da API a loja mais próxima que entrega no endereço, com suas categorias e produtos.
    /// SUPOSIÇÃO: sem endereço salvo, usa o centro de São Paulo como ponto de busca.
    func loadFromAPI(_ client: APIClient, near address: Address?) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            var lat = -23.5505, lng = -46.6333 // SUPOSIÇÃO: centro de SP sem endereço
            if let address, let located = try? await BackendStore.geocoded(address),
               let la = located.lat, let ln = located.lng {
                lat = la; lng = ln
            }
            point = (lat, lng)
            let stores: StoresResponse = try await client.send(
                "GET", "v1/stores", query: [URLQueryItem(name: "lat", value: "\(lat)"), URLQueryItem(name: "lng", value: "\(lng)")])
            guard let apiStore = stores.stores.first else { throw APIError.noStore }
            let store = StoreInfo(api: apiStore)

            let cats: CategoriesResponse = try await client.send("GET", "v1/categories")
            var apiProducts: [APIProduct] = []
            var offset: Int? = 0
            while let current = offset, apiProducts.count < 300 {
                let page: ProductsResponse = try await client.send(
                    "GET", "v1/stores/\(store.id)/products", query: [URLQueryItem(name: "offset", value: "\(current)")])
                apiProducts += page.products
                offset = page.nextOffset
            }

            allCategories = cats.categories.map { Category(id: $0.id, name: $0.name, symbol: Self.filledSymbol($0.icon)) }
            categories = allCategories.filter { c in apiProducts.contains { $0.categoryId == c.id } }
            products = apiProducts.map { product(from: $0, store: store, client: client) }
            storeName = store.name
            pricing = store.pricing
            self.store = store
            remember([store])
            source = .api(storeID: store.id)
        } catch is CancellationError {
            // Troca de endereço ou servidor no meio: a nova carga assume.
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "Não deu para carregar o catálogo."
        }
    }

    /// A API guarda o nome base do SF Symbol (ex.: "drop"); o app usa a versão preenchida.
    private static func filledSymbol(_ name: String) -> String {
        name.hasSuffix(".fill") ? name : "\(name).fill"
    }
}
