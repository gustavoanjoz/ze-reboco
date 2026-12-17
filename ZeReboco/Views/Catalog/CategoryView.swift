import SwiftUI

/// Lista de produtos de uma categoria.
struct CategoryView: View {
    let category: Category

    var body: some View {
        List(SampleData.products(in: category)) { product in
            NavigationLink(value: product) {
                ProductRow(product: product)
            }
        }
        .listStyle(.plain)
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
    }
}

#Preview {
    NavigationStack {
        CategoryView(category: SampleData.categories[0])
    }
    .environment(CartStore(persists: false))
}
