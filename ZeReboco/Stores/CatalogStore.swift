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
    /// Última falha ao carregar (para a tela escolher o ícone e o texto certos).
    private(set) var lastError: Error?
    /// Quando o catálogo mostrado veio do servidor (agora ou do catálogo salvo).
    private(set) var updatedAt: Date?
    /// O catálogo na tela é o salvo no aparelho e a atualização falhou.
    private(set) var isShowingSaved = false
    /// Servidor + endereço do catálogo atual (chave do catálogo salvo).
    private var cacheKey: String?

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

    /// Busca por um termo na loja da Início: no servidor (primeira página) ou no catálogo de teste.
    func searchStore(_ term: String, client: APIClient?) async -> [Product] {
        guard case .api = source, let client else { return search(term) }
        let page: ProductsResponse? = try? await client.send(
            "GET", "v1/stores/\(store.id)/products", query: [URLQueryItem(name: "q", value: term)])
        let store = store
        return page?.products.map { product(from: $0, store: store, client: client) } ?? []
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
        lastError = nil
        updatedAt = nil
        isShowingSaved = false
        cacheKey = nil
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
    /// A lista atual (às vezes a salva no aparelho) só é trocada quando a primeira página chega:
    /// sem internet, as lojas salvas continuam na tela.
    func resetNearby(_ client: APIClient) async {
        guard !isLoadingNearby else { return }
        isLoadingNearby = true
        defer { isLoadingNearby = false }
        do {
            let page = try await nearbyPage(client, offset: 0)
            let stores = page.stores.map { StoreInfo(api: $0, client: client) }
            remember(stores)
            nearby = stores
            nearbyNextOffset = page.nextOffset
            saveSnapshot()
        } catch {
            nearbyNextOffset = nil
        }
    }

    private func nearbyPage(_ client: APIClient, offset: Int) async throws -> StoresResponse {
        try await client.send("GET", "v1/stores", query: [
            URLQueryItem(name: "lat", value: "\(point.lat)"), URLQueryItem(name: "lng", value: "\(point.lng)"),
            URLQueryItem(name: "scope", value: "all"), URLQueryItem(name: "offset", value: "\(offset)"),
            URLQueryItem(name: "limit", value: "20"),
        ])
    }

    /// Próxima página de lojas (chamado quando a pessoa chega ao fim da lista).
    func loadMoreNearby(_ client: APIClient) async {
        guard let offset = nearbyNextOffset, !isLoadingNearby else { return }
        isLoadingNearby = true
        defer { isLoadingNearby = false }
        do {
            let page = try await nearbyPage(client, offset: offset)
            let stores = page.stores.map { StoreInfo(api: $0, client: client) }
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
        let key = "\(client.baseURL.absoluteString)|\(address?.id.uuidString ?? "")"
        if key != cacheKey {
            // Outro servidor ou endereço: mostra na hora o catálogo salvo dele, se houver.
            // Sem catálogo salvo, esvazia (nunca mostra o catálogo de teste com servidor ligado).
            cacheKey = key
            if let snapshot = await CatalogCache.load(key: key) {
                apply(snapshot)
            } else {
                clearForServer()
            }
        }
        isLoading = true
        errorMessage = nil
        lastError = nil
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
            let store = StoreInfo(api: apiStore, client: client)

            let cats: CategoriesResponse = try await client.send("GET", "v1/categories")
            // Só o que a Início mostra: 2 páginas (60 produtos) pedidas ao mesmo tempo, em vez de
            // baixar o catálogo inteiro. Categoria e busca carregam aos poucos, direto do servidor.
            let path = "v1/stores/\(store.id)/products"
            async let first: ProductsResponse = client.send("GET", path, query: [URLQueryItem(name: "offset", value: "0")])
            async let second: ProductsResponse? = try? client.send("GET", path, query: [URLQueryItem(name: "offset", value: "\(Self.pageSize)")])
            let firstPage = try await first
            var apiProducts = firstPage.products
            if firstPage.nextOffset != nil, let page = await second { apiProducts += page.products }
            var seenIDs = Set<String>()
            apiProducts = apiProducts.filter { seenIDs.insert($0.id).inserted }

            allCategories = cats.categories.map { Category(id: $0.id, name: $0.name, symbol: Self.filledSymbol($0.icon)) }
            // A grade da Início mostra todas as categorias do app (os produtos de cada uma vêm do servidor).
            categories = allCategories
            products = apiProducts.map { product(from: $0, store: store, client: client) }
            storeName = store.name
            pricing = store.pricing
            self.store = store
            remember([store])
            source = .api(storeID: store.id)
            updatedAt = .now
            isShowingSaved = false
            saveSnapshot()
        } catch is CancellationError {
            // Troca de endereço ou servidor no meio: a nova carga assume.
        } catch {
            lastError = error
            let reason = (error as? LocalizedError)?.errorDescription ?? "Não deu para carregar o catálogo."
            if !products.isEmpty, let updatedAt {
                isShowingSaved = true
                errorMessage = "\(reason) Mostrando o catálogo salvo \(Self.relative(updatedAt))."
            } else {
                errorMessage = reason
            }
        }
    }

    // MARK: Catálogo salvo no aparelho

    private func apply(_ snapshot: CatalogSnapshot) {
        store = snapshot.store
        storeName = snapshot.store.name
        pricing = snapshot.store.pricing
        categories = snapshot.categories
        allCategories = snapshot.allCategories
        products = snapshot.products
        nearby = snapshot.nearby
        nearbyNextOffset = nil
        knownStores = [:]
        remember([snapshot.store] + snapshot.nearby)
        if snapshot.point.count == 2 { point = (snapshot.point[0], snapshot.point[1]) }
        source = .api(storeID: snapshot.store.id)
        updatedAt = snapshot.savedAt
        isShowingSaved = true
    }

    private func clearForServer() {
        categories = []
        allCategories = []
        products = []
        nearby = []
        nearbyNextOffset = nil
        knownStores = [:]
        updatedAt = nil
        isShowingSaved = false
    }

    private func saveSnapshot() {
        guard let cacheKey, case .api = source, !products.isEmpty else { return }
        CatalogCache.save(CatalogSnapshot(
            key: cacheKey, savedAt: updatedAt ?? .now, store: store, categories: categories,
            allCategories: allCategories, products: products, nearby: Array(nearby.prefix(20)),
            point: [point.lat, point.lng]))
    }

    /// "hoje às 14:05", "ontem às 09:10" ou "em 12/12 às 18:00".
    static func relative(_ date: Date) -> String {
        let time = date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "pt_BR")))
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "de hoje às \(time)" }
        if calendar.isDateInYesterday(date) { return "de ontem às \(time)" }
        let day = date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(Locale(identifier: "pt_BR")))
        return "de \(day) às \(time)"
    }

    /// Tamanho da página de produtos da API (/v1/stores/:id/products).
    static let pageSize = 30

    /// A API guarda o nome base do SF Symbol (ex.: "drop"); o app usa a versão preenchida.
    private static func filledSymbol(_ name: String) -> String {
        name.hasSuffix(".fill") ? name : "\(name).fill"
    }
}
