import SwiftUI

/// Aba Início: categorias e destaques da loja.
struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CatalogStore.self) private var catalog
    @Environment(AccountStore.self) private var account
    @State private var isChoosingAddress = false

    /// 4 colunas normalmente; 2 nos tamanhos de acessibilidade do Dynamic Type.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        return Array(repeating: GridItem(.flexible(), spacing: Spacing.md), count: count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    addressBar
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
            .sheet(isPresented: $isChoosingAddress) { AddressChooserView() }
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
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    if let promised = promisedTime(from: context.date) {
                        Text("Pedindo agora, chega até \(promised.formatted(date: .omitted, time: .shortened))")
                            .font(.inter(.subheadline, .semibold))
                    }
                }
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

    /// Barra "Entregar em": endereço escolhido, com toque para trocar.
    private var addressBar: some View {
        Button {
            isChoosingAddress = true
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: account.selectedAddress?.symbol ?? "location.fill")
                    .foregroundStyle(Color.brand)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Entregar em")
                        .font(.inter(.caption))
                        .foregroundStyle(.secondary)
                    Text(account.selectedAddress?.firstLine ?? "Escolha o endereço de entrega")
                        .font(.inter(.subheadline, .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.md)
        .accessibilityHint("Toque para trocar o endereço")
    }

    /// Horário prometido: agora + o maior tempo da faixa de entrega ("20–35 min" → 35).
    private func promisedTime(from now: Date) -> Date? {
        let numbers = catalog.pricing.eta.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard let minutes = numbers.max(), minutes > 0 else { return nil }
        return now.addingTimeInterval(TimeInterval(minutes * 60))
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
    HomeView().environment(CartStore(persists: false)).environment(CatalogStore()).environment(AccountStore()).tint(.brand)
}
