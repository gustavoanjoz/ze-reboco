import SwiftUI

/// Aba Início: categorias e destaques da loja.
struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 4 colunas normalmente; 2 nos tamanhos de acessibilidade do Dynamic Type.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(), spacing: Spacing.md), count: count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    deliveryBanner
                    categoriesSection
                    featuredSection
                }
                .padding(.vertical)
            }
            .navigationTitle("Zé Reboco")
            .navigationDestination(for: Category.self) { CategoryView(category: $0) }
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
        }
    }

    private var deliveryBanner: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: "bolt.car.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Entrega em \(SampleData.deliveryETA)")
                    .font(.headline)
                Text("Frete grátis acima de \(Money.format(cents: SampleData.freeDeliveryFromCents))")
                    .font(.subheadline)
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .brandGlassCard()
        .padding(.horizontal, Spacing.md)
        .accessibilityElement(children: .combine)
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Categorias")
                .font(.title3.bold())
                .padding(.horizontal, Spacing.md)
            LazyVGrid(columns: columns, spacing: Spacing.md) {
                ForEach(SampleData.categories) { category in
                    NavigationLink(value: category) {
                        VStack(spacing: Spacing.sm) {
                            ProductThumbnail(symbol: category.symbol, size: 60)
                            Text(category.name)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Spacing.md)
        }
    }

    private var featuredSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Destaques")
                .font(.title3.bold())
                .padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(SampleData.featured) { product in
                        NavigationLink(value: product) {
                            ProductCard(product: product)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }
}

#Preview {
    HomeView().environment(CartStore(persists: false)).tint(.brand)
}
