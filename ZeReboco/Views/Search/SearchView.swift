import SwiftUI

/// Aba Busca: campo de busca nativo (`.searchable`) sobre a lista de produtos.
struct SearchView: View {
    @State private var query = ""

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }
    private var results: [Product] { SampleData.search(trimmedQuery) }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Busca")
                .searchable(text: $query, prompt: "Produtos e categorias")
                .autocorrectionDisabled()
                .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
                .navigationDestination(for: Category.self) { CategoryView(category: $0) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if trimmedQuery.isEmpty {
            suggestions
        } else if results.isEmpty {
            ContentUnavailableView.search(text: trimmedQuery)
        } else {
            List(results) { product in
                NavigationLink(value: product) {
                    ProductRow(product: product)
                }
            }
            .listStyle(.plain)
        }
    }

    private var suggestions: some View {
        List {
            Section("Sugestões") {
                ForEach(SampleData.searchSuggestions, id: \.self) { term in
                    Button {
                        query = term
                    } label: {
                        Label(term, systemImage: "magnifyingglass")
                            .foregroundStyle(.primary)
                    }
                }
            }
            Section("Categorias") {
                ForEach(SampleData.categories) { category in
                    NavigationLink(value: category) {
                        Label {
                            Text(category.name)
                        } icon: {
                            Image(systemName: category.symbol)
                                .foregroundStyle(Color.brand)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

#Preview {
    SearchView().environment(CartStore(persists: false)).tint(.brand)
}
