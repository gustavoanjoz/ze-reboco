import SwiftUI

/// Produtos de uma categoria da loja da Início, carregados aos poucos do servidor,
/// com busca dentro da categoria e puxar para atualizar.
struct CategoryView: View {
    @Environment(CatalogStore.self) private var catalog
    let category: Category
    @State private var query = ""
    @State private var model: StoreCatalogModel?

    var body: some View {
        Group {
            if let model {
                ProductResultsList(model: model, query: query, categoryID: category.id,
                                   emptyMessage: "\(catalog.storeDisplayName) ainda não tem produtos de \(category.name).")
            } else {
                Color.clear
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Buscar em \(category.name)")
        .autocorrectionDisabled()
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            if model?.store.id != catalog.store.id { model = StoreCatalogModel(store: catalog.store) }
        }
    }
}

#Preview {
    NavigationStack {
        CategoryView(category: SampleData.categories[0])
    }
    .environment(CartStore(persists: false)).environment(CatalogStore()).environment(BackendStore())
}
