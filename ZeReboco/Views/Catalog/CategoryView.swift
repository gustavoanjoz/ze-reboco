import SwiftUI

/// Lista de produtos de uma categoria, com busca dentro dela e puxar para atualizar.
struct CategoryView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(\.reloadCatalog) private var reloadCatalog
    let category: Category
    @State private var query = ""

    private var products: [Product] {
        let all = catalog.products(in: category)
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return all }
        let ids = Set(catalog.search(trimmed).map(\.id))
        return all.filter { ids.contains($0.id) }
    }

    var body: some View {
        List(products) { product in
            NavigationLink(value: product) {
                ProductRow(product: product)
            }
        }
        .listStyle(.plain)
        .overlay {
            if products.isEmpty && !query.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Buscar em \(category.name)")
        .autocorrectionDisabled()
        .refreshable { await reloadCatalog() }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
    }
}

#Preview {
    NavigationStack {
        CategoryView(category: SampleData.categories[0])
    }
    .environment(CartStore(persists: false)).environment(CatalogStore())
}
