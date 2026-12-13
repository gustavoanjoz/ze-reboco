import SwiftUI

/// Aba Início: topo com ZB, endereço e conta; carrossel de banners; categorias em 2x5; destaques.
struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CatalogStore.self) private var catalog
    @Environment(AccountStore.self) private var account
    @Environment(AppRouter.self) private var router
    @State private var isChoosingAddress = false

    /// 5 colunas (2 linhas de 5, a última é "Todas"); 3 nos tamanhos de acessibilidade.
    private var columnCount: Int { dynamicTypeSize.isAccessibilitySize ? 3 : 5 }
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: columnCount)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    VStack(spacing: Spacing.md) {
                        topBar
                        HomeBannerCarousel(slides: bannerSlides)
                    }
                    .padding(.top, Spacing.sm)
                    .background { HeroBanner() }
                    if let error = catalog.errorMessage {
                        Label(error, ph: "exclamationmark.triangle")
                            .font(.inter(.subheadline))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, Spacing.md)
                    }
                    categoriesSection
                    featuredSection
                }
                .padding(.bottom)
            }
            .background(Color.canvas)
            .navigationTitle("Início")
            // O topo (ZB, endereço, conta) é desenhado pela própria tela.
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $isChoosingAddress) { AddressChooserView() }
            .overlay { if catalog.isLoading && catalog.products.isEmpty { ProgressView() } }
            .navigationDestination(for: Category.self) { CategoryView(category: $0) }
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
            .navigationDestination(for: AllCategoriesRoute.self) { _ in AllCategoriesView() }
        }
    }

    /// ZB · endereço · conta. Enquanto não houver foto de perfil, a conta é um ícone de usuário.
    private var topBar: some View {
        HStack(spacing: Spacing.sm) {
            Text("ZB")
                .font(.brand(.title2, .extraBold))
                .accessibilityLabel("Zé Reboco")
                .accessibilityAddTraits(.isHeader)

            Button {
                isChoosingAddress = true
            } label: {
                HStack(spacing: Spacing.xs) {
                    PhIcon(account.selectedAddress?.symbol ?? "location.fill", size: 16)
                    Text(account.selectedAddress?.firstLine ?? "Escolha o endereço")
                        .lineLimit(1)
                    PhIcon("chevron.down", size: 12)
                }
                .font(.inter(.subheadline, .semibold))
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: 44)
                .background(.white.opacity(0.2), in: Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Entregar em \(account.selectedAddress?.firstLine ?? "endereço não escolhido")")
            .accessibilityHint("Toque para trocar o endereço de entrega")

            Button {
                router.selectedTab = .account
            } label: {
                Circle()
                    .fill(.white.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .overlay { PhIcon("person.fill", size: 20) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sua conta")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, Spacing.md)
    }

    /// 3 banners por enquanto: prazo de entrega, frete e uma categoria em destaque.
    private var bannerSlides: [HomeBannerCarousel.Slide] {
        var slides: [HomeBannerCarousel.Slide] = [
            .init(id: "prazo", kicker: "Entrega em", title: catalog.pricing.eta,
                  subtitle: promisedText, symbol: "bolt.fill", style: .ink),
        ]
        if let freeFrom = catalog.pricing.freeFromCents {
            slides.append(.init(id: "frete", kicker: "Frete grátis", title: "Acima de \(Money.format(cents: freeFrom))",
                                subtitle: "Juntou o material da obra? A entrega é por nossa conta.",
                                symbol: "shippingbox.fill", style: .success))
        } else {
            slides.append(.init(id: "frete", kicker: catalog.storeName,
                                title: "Entrega \(Money.format(cents: catalog.pricing.feeCents))",
                                subtitle: "Pagamento na entrega, por Pix ou dinheiro.",
                                symbol: "shippingbox.fill", style: .success))
        }
        let highlight = catalog.categories.first { $0.id == "tintas" } ?? catalog.categories.first
        if let highlight {
            slides.append(.init(id: "categoria", kicker: "Para a sua obra", title: highlight.name,
                                subtitle: "Tudo o que falta, sem sair do canteiro.",
                                category: highlight, style: .brand))
        }
        return slides
    }

    private var promisedText: String {
        guard let promised = promisedTime(from: .now) else { return catalog.storeName }
        return "Pedindo agora, chega até \(promised.formatted(date: .omitted, time: .shortened))"
    }

    /// Horário prometido: agora + o maior tempo da faixa de entrega ("20–35 min" → 35).
    private func promisedTime(from now: Date) -> Date? {
        let numbers = catalog.pricing.eta.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard let minutes = numbers.max(), minutes > 0 else { return nil }
        return now.addingTimeInterval(TimeInterval(minutes * 60))
    }

    /// Até 9 categorias e, na última casa, "Todas".
    private var categoriesSection: some View {
        let shown = Array(catalog.categories.prefix(columnCount * 2 - 1))
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Categorias")
                .font(.brand(.title3))
                .padding(.horizontal, Spacing.md)
            LazyVGrid(columns: columns, alignment: .center, spacing: Spacing.md) {
                ForEach(shown) { category in
                    NavigationLink(value: category) {
                        categoryTile(name: category.name) {
                            CategoryIcon(category: category, size: 56, overflows: true)
                        }
                    }
                    .buttonStyle(.plain)
                }
                NavigationLink(value: AllCategoriesRoute()) {
                    categoryTile(name: "Todas") {
                        RoundedRectangle(cornerRadius: 56 * 0.22, style: .continuous)
                            .fill(Color.surface)
                            .frame(width: 56, height: 56)
                            .overlay { PhIcon("square.grid.2x2.fill", size: 24).foregroundStyle(.secondary) }
                            .padding(.top, 56 * 0.16)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Todas as categorias")
            }
            .padding(.horizontal, Spacing.md)
        }
    }

    private func categoryTile(name: String, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: Spacing.xs) {
            icon()
            Text(name)
                .font(.inter(.caption2, .medium))
                .foregroundStyle(.primary)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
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
    HomeView().environment(CartStore(persists: false)).environment(CatalogStore()).environment(AccountStore()).environment(AppRouter())
}

/// Banner laranja grande do topo da Início: laranja cheio em cima, que vai se apagando até
/// a cor do fundo (claro ou escuro). Estica para cima para cobrir a área da barra de status
/// e o "puxão" da rolagem.
private struct HeroBanner: View {
    var body: some View {
        GeometryReader { proxy in
            let extra: CGFloat = 600
            let total = proxy.size.height + extra
            let fadeStart = (total - 140) / total
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: .brandDeep, location: 0),
                        .init(color: .brand, location: fadeStart * 0.85),
                        .init(color: .brand, location: fadeStart),
                        .init(color: .canvas, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                // Brilho suave para o laranja não ficar chapado.
                RadialGradient(colors: [.white.opacity(0.18), .clear], center: .topTrailing,
                               startRadius: 10, endRadius: 360)
                    .blendMode(.softLight)
            }
            .frame(height: total)
            .offset(y: -extra)
        }
    }
}
