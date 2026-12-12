import SwiftUI

/// Aba Início: categorias e destaques da loja.
struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CatalogStore.self) private var catalog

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
                    if let error = catalog.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.inter(.subheadline))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, Spacing.md)
                    }
                    categoriesSection
                    featuredSection
                }
                .padding(.vertical)
            }
            .navigationTitle("Zé Reboco")
            .overlay { if catalog.isLoading && catalog.products.isEmpty { ProgressView() } }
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
                Text("Entrega em \(catalog.pricing.eta)")
                    .font(.brand(.headline))
                Text(bannerSubtitle)
                    .font(.inter(.subheadline))
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .brandGlassCard()
        .padding(.horizontal, Spacing.md)
        .accessibilityElement(children: .combine)
    }

    private var bannerSubtitle: String {
        if let freeFrom = catalog.pricing.freeFromCents {
            return "Frete grátis acima de \(Money.format(cents: freeFrom))"
        }
        return "\(catalog.storeName) · entrega \(Money.format(cents: catalog.pricing.feeCents))"
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Categorias")
                .font(.brand(.title3))
                .padding(.horizontal, Spacing.md)
            LazyVGrid(columns: columns, spacing: Spacing.md) {
                ForEach(catalog.categories) { category in
                    NavigationLink(value: category) {
                        VStack(spacing: Spacing.sm) {
                            ProductThumbnail(symbol: category.symbol, size: 60)
                            Text(category.name)
                                .font(.inter(.caption, .medium))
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
                .font(.brand(.title3))
                .padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(catalog.featured) { product in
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
    HomeView().environment(CartStore(persists: false)).environment(CatalogStore()).tint(.brand)
}
