import SwiftUI
import Observation

/// Produtos de uma loja, carregados aos poucos (30 por página) conforme a rolagem,
/// com busca e filtro de categoria feitos no servidor. Na loja do catálogo de teste, filtra no aparelho.
@Observable
@MainActor
final class StoreCatalogModel {
    let store: StoreInfo
    private(set) var products: [Product] = []
    private(set) var nextOffset: Int? = 0
    private(set) var isLoading = false
    /// Última falha. Com ela, a rolagem não tenta sozinha de novo (evita repetir sem parar em
    /// internet ruim); a pessoa toca em "Tentar de novo".
    private(set) var error: Error?
    /// Categorias que já apareceram nos produtos desta loja (para os filtros).
    private(set) var categoryIDs: [String] = []

    init(store: StoreInfo) { self.store = store }

    /// Cada reload (nova busca, outro filtro, puxar para atualizar) invalida respostas antigas
    /// que ainda estejam chegando: só a resposta da busca atual entra na lista.
    private var generation = 0

    /// Recomeça da primeira página. A lista antiga fica na tela até a nova chegar (sem piscar).
    func reload(query: String, categoryID: String?, catalog: CatalogStore, client: APIClient?) async {
        generation += 1
        nextOffset = 0
        error = nil
        isLoading = false
        await fetch(offset: 0, query: query, categoryID: categoryID, catalog: catalog, client: client, replace: true)
    }

    func loadMore(query: String, categoryID: String?, catalog: CatalogStore, client: APIClient?, retrying: Bool = false) async {
        guard let offset = nextOffset, offset > 0, !isLoading, error == nil || retrying else { return }
        await fetch(offset: offset, query: query, categoryID: categoryID, catalog: catalog, client: client, replace: false)
    }

    private func fetch(offset: Int, query: String, categoryID: String?, catalog: CatalogStore,
                       client: APIClient?, replace: Bool) async {
        let trimmed = query.trimmingCharacters(in: .whitespaces)

        guard let client, !store.isSample else {
            // Catálogo de teste: tudo já está no aparelho.
            var list = trimmed.isEmpty ? catalog.products : catalog.search(trimmed)
            if let categoryID { list = list.filter { $0.categoryID == categoryID } }
            products = list
            nextOffset = nil
            rememberCategories(catalog.products)
            return
        }

        let myGeneration = generation
        isLoading = true
        error = nil
        defer { if myGeneration == generation { isLoading = false } }
        var items = [URLQueryItem(name: "offset", value: "\(offset)")]
        if !trimmed.isEmpty { items.append(URLQueryItem(name: "q", value: trimmed)) }
        if let categoryID { items.append(URLQueryItem(name: "category", value: categoryID)) }
        do {
            let page: ProductsResponse = try await client.send("GET", "v1/stores/\(store.id)/products", query: items)
            guard myGeneration == generation else { return }
            let new = page.products.map { catalog.product(from: $0, store: store, client: client) }
            if replace {
                products = new
            } else {
                let seen = Set(products.map(\.id))
                products += new.filter { !seen.contains($0.id) }
            }
            nextOffset = page.nextOffset
            if trimmed.isEmpty && categoryID == nil { rememberCategories(new) }
        } catch {
            guard myGeneration == generation, !Task.isCancelled, !(error is CancellationError) else { return }
            if replace { products = [] }
            // Mantém nextOffset: "Tentar de novo" continua da mesma página.
            self.error = error
        }
    }

    private func rememberCategories(_ products: [Product]) {
        for id in products.map(\.categoryID) where !categoryIDs.contains(id) { categoryIDs.append(id) }
    }
}

/// Tela da loja: capa na cor dela, avatar, prazo e taxa, e o catálogo com busca e categorias.
struct StoreView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(BackendStore.self) private var backend
    @State private var model: StoreCatalogModel
    @State private var query = ""
    @State private var categoryID: String?

    init(store: StoreInfo) {
        _model = State(initialValue: StoreCatalogModel(store: store))
    }

    private var store: StoreInfo { model.store }
    private var reloadKey: String { "\(query)|\(categoryID ?? "")" }

    var body: some View {
        List {
            Section {
                header
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                if model.categoryIDs.count > 1 { categoryChips }
            }

            Section {
                if model.products.isEmpty && (model.isLoading || (model.nextOffset == 0 && model.error == nil)) {
                    ProductRowsSkeleton()
                }
                ForEach(model.products) { product in
                    NavigationLink(value: product) { ProductRow(product: product) }
                        .onAppear {
                            if product.id == model.products.last?.id {
                                Task { await model.loadMore(query: query, categoryID: categoryID, catalog: catalog, client: backend.client) }
                            }
                        }
                }
                if model.isLoading && !model.products.isEmpty {
                    HStack { Spacer(); ProgressView(); Spacer() }
                        .listRowSeparator(.hidden)
                } else if let error = model.error, !model.products.isEmpty {
                    InlineErrorCard(message: (error as? LocalizedError)?.errorDescription ?? "Não deu para carregar mais.") {
                        await model.loadMore(query: query, categoryID: categoryID, catalog: catalog,
                                             client: backend.client, retrying: true)
                    }
                    .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if !model.isLoading && model.products.isEmpty {
                if let error = model.error {
                    ErrorStateView(error: error) {
                        await model.reload(query: query, categoryID: categoryID, catalog: catalog, client: backend.client)
                    }
                } else if !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
        .navigationTitle(store.name)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar nesta loja")
        .autocorrectionDisabled()
        .refreshable {
            await model.reload(query: query, categoryID: categoryID, catalog: catalog, client: backend.client)
        }
        .task(id: reloadKey) {
            // Espera a pessoa parar de digitar antes de buscar no servidor.
            if !query.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            await model.reload(query: query, categoryID: categoryID, catalog: catalog, client: backend.client)
        }
    }

    private var header: some View {
        let color = store.brandColorHex.flatMap(Color.init(hex:)) ?? .brand
        return VStack(spacing: Spacing.sm) {
            StoreAvatar(name: store.name, colorHex: store.brandColorHex, size: 72)
                .overlay { Circle().strokeBorder(Color.canvas, lineWidth: 3) }
                .padding(.top, 56)
            Text(store.name)
                .font(.brand(.title2, .extraBold))
                .multilineTextAlignment(.center)
            if !store.placeLine.isEmpty {
                Text(store.placeLine)
                    .font(.inter(.subheadline))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: Spacing.sm) {
                infoPill(store.etaText, symbol: "clock")
                infoPill(store.deliveryFeeCents == 0 ? "Entrega grátis" : Money.format(cents: store.deliveryFeeCents), symbol: "bicycle")
                if store.minOrderCents > 0 {
                    infoPill("Mín. \(Money.format(cents: store.minOrderCents))", symbol: "cart")
                }
            }
            if !store.isOpen || !store.deliversHere {
                Label(store.isOpen ? "Esta loja não entrega no seu endereço" : "Fechada agora",
                      ph: "exclamationmark.circle", size: 16)
                    .font(.inter(.footnote, .semibold))
                    .foregroundStyle(Color.danger)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.md)
        .background(alignment: .top) {
            LinearGradient(colors: [color, color.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 140)
        }
    }

    private func infoPill(_ text: String, symbol: String) -> some View {
        Label(text, ph: symbol, size: 14)
            .font(.inter(.footnote, .semibold))
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: 30)
            .background(Color.surface, in: Capsule())
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                chip("Tudo", selected: categoryID == nil) { categoryID = nil }
                ForEach(model.categoryIDs, id: \.self) { id in
                    let name = catalog.allCategories.first { $0.id == id }?.name ?? id
                    chip(name, selected: categoryID == id) { categoryID = id }
                }
            }
            .padding(.horizontal, Spacing.md)
        }
        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: 0, bottom: Spacing.xs, trailing: 0))
        .listRowSeparator(.hidden)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.inter(.subheadline, .medium))
                .foregroundStyle(selected ? Color(.systemBackground) : .primary)
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: 34)
                .background(selected ? Color.primary : Color.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview {
    NavigationStack { StoreView(store: .sample) }
        .environment(CatalogStore()).environment(BackendStore()).environment(CartStore(persists: false))
}
