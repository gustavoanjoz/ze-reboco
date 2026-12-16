import SwiftUI

/// Aba Início: topo com ZB, endereço e conta; carrossel de banners; categorias em 2x5; destaques.
struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CatalogStore.self) private var catalog
    @Environment(AccountStore.self) private var account
    @Environment(AppRouter.self) private var router
    @Environment(OrderStore.self) private var orders
    @Environment(BackendStore.self) private var backend
    @State private var isChoosingAddress = false
    @State private var isShowingAccount = false
    @State private var pullDistance: CGFloat = 0
    @State private var isRefreshing = false
    @Environment(\.reloadCatalog) private var reloadCatalog
    @Environment(SnackbarCenter.self) private var snackbar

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
                    if catalog.products.isEmpty && catalog.isLoading {
                        // Primeira abertura (sem catálogo salvo): formato da tela enquanto carrega.
                        HomeSkeleton(columns: columns)
                    } else if catalog.products.isEmpty, let error = catalog.lastError {
                        // Primeira abertura sem internet e sem catálogo salvo: tela de falha inteira.
                        ErrorStateView(error: error) { await reloadCatalog() }
                            .frame(minHeight: 360)
                    } else {
                        if let error = catalog.errorMessage {
                            InlineErrorCard(message: error) { await reloadCatalog() }
                                .padding(.horizontal, Spacing.md)
                        }
                        categoriesSection
                        reorderSection
                        projectsSection
                        featuredSection
                        cheapSection
                        nearbyStoresSection
                    }
                }
                .padding(.bottom)
            }
            // Puxar para atualizar. O indicador nativo some atrás do banner laranja,
            // então a tela desenha o próprio (seta que gira e depois um spinner branco).
            .refreshable {
                isRefreshing = true
                await reloadCatalog()
                isRefreshing = false
                if let error = catalog.errorMessage {
                    snackbar.show(error, tone: .error)
                } else {
                    snackbar.show("Tudo atualizado", tone: .success)
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                max(0, -(geo.contentOffset.y + geo.contentInsets.top))
            } action: { _, pulled in
                pullDistance = pulled
            }
            .overlay(alignment: .top) {
                PullIndicator(progress: min(pullDistance / 90, 1), isRefreshing: isRefreshing)
                    .padding(.top, Spacing.xs)
                    .opacity(isRefreshing || pullDistance > 8 ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: isRefreshing)
            }
            .background(Color.canvas)
            .navigationTitle("Início")
            // O topo (ZB, endereço, conta) é desenhado pela própria tela.
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $isChoosingAddress) { AddressChooserView() }
            .navigationDestination(for: Category.self) { CategoryView(category: $0) }
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
            .navigationDestination(for: AllCategoriesRoute.self) { _ in AllCategoriesView() }
            .navigationDestination(isPresented: $isShowingAccount) { AccountView() }
            .navigationDestination(for: StoreInfo.self) { StoreView(store: $0) }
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
                isShowingAccount = true
            } label: {
                UserAvatar(size: 44, placeholderFill: AnyShapeStyle(.white.opacity(0.2)))
                    .overlay { Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5) }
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

    /// Produtos de pedidos já entregues que ainda estão no catálogo atual (mais recentes primeiro).
    private var reorderProducts: [Product] {
        let available = Dictionary(catalog.products.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var seen = Set<String>()
        return orders.pastOrders
            .sorted { $0.createdAt > $1.createdAt }
            .flatMap(\.items)
            .compactMap { available[$0.product.id] }
            .filter { seen.insert($0.id).inserted }
            .prefix(10)
            .map { $0 }
    }

    /// "Peça de novo": só aparece depois do primeiro pedido entregue.
    @ViewBuilder
    private var reorderSection: some View {
        let products = reorderProducts
        if !products.isEmpty {
            productCarousel("Peça de novo", products: products)
        }
    }

    /// "Para o seu projeto": tarefas comuns de quem faz as coisas em casa, cada uma leva à categoria certa.
    private var projectsSection: some View {
        let byID = Dictionary(catalog.categories.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let projects = HomeProject.all.compactMap { project in byID[project.categoryID].map { (project, $0) } }
        return VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Para o seu projeto")
                .font(.brand(.title3))
                .padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: Spacing.md) {
                    ForEach(projects, id: \.0.id) { project, category in
                        NavigationLink(value: category) {
                            VStack(alignment: .leading, spacing: Spacing.sm) {
                                CategoryIcon(category: category, size: 48)
                                Spacer(minLength: 0)
                                Text(project.title)
                                    .font(.brand(.headline, .bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2, reservesSpace: true)
                                    .multilineTextAlignment(.leading)
                                Text(project.subtitle)
                                    .font(.inter(.caption))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2, reservesSpace: true)
                                    .multilineTextAlignment(.leading)
                            }
                            .frame(width: 150, height: 170, alignment: .leading)
                            .card()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private func productCarousel(_ title: String, products: [Product]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(title)
                .font(.brand(.title3))
                .padding(.horizontal, Spacing.md)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(products) { product in
                        NavigationLink(value: product) { ProductCard(product: product) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private var featuredSection: some View {
        productCarousel("Destaques", products: catalog.featured)
    }

    /// Última seção, quase infinita: todas as lojas por distância, 20 de cada vez, carregando ao rolar.
    private var nearbyStoresSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Lojas perto de você")
                .font(.brand(.title3))
                .accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: 0) {
                ForEach(catalog.nearby) { store in
                    NavigationLink(value: store) { StoreRow(store: store) }
                        .buttonStyle(.plain)
                        .onAppear {
                            if store.id == catalog.nearby.last?.id, let client = backend.client {
                                Task { await catalog.loadMoreNearby(client) }
                            }
                        }
                    if store.id != catalog.nearby.last?.id { Divider().padding(.leading, 68) }
                }
                if catalog.isLoadingNearby {
                    ProgressView().padding(Spacing.md)
                } else if catalog.nearby.isEmpty {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Nenhuma loja perto deste endereço ainda.")
                            .font(.inter(.subheadline))
                            .foregroundStyle(.secondary)
                        Button("Trocar endereço") { isChoosingAddress = true }
                            .font(.inter(.subheadline, .semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, Spacing.sm)
                }
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    /// Itens baratos para completar o pedido (e chegar ao frete grátis).
    @ViewBuilder
    private var cheapSection: some View {
        let cheap = catalog.products.filter { $0.priceCents <= 2000 }.sorted { $0.priceCents < $1.priceCents }.prefix(12)
        if !cheap.isEmpty {
            productCarousel("Até R$ 20", products: Array(cheap))
        }
    }
}

/// Indicador do puxar para atualizar na Início, em branco sobre o laranja:
/// a seta gira conforme puxa e vira spinner enquanto atualiza.
private struct PullIndicator: View {
    let progress: CGFloat
    let isRefreshing: Bool

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(0.22)).frame(width: 36, height: 36)
            if isRefreshing {
                ProgressView().tint(.white)
            } else {
                Circle()
                    .trim(from: 0, to: progress * 0.85)
                    .stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .frame(width: 20, height: 20)
                    .rotationEffect(.degrees(-90 + progress * 270))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Tarefa de casa que leva a uma categoria (seção "Para o seu projeto" da Início).
struct HomeProject: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let categoryID: String

    static let all: [HomeProject] = [
        .init(id: "pintar", title: "Pintar um quarto", subtitle: "Tinta, rolo, fita e lona", categoryID: "tintas"),
        .init(id: "torneira", title: "Trocar a torneira", subtitle: "Torneira, veda-rosca e chave", categoryID: "hidraulica"),
        .init(id: "luminaria", title: "Instalar luminária", subtitle: "Lâmpada, fio e fita isolante", categoryID: "iluminacao"),
        .init(id: "quadro", title: "Pendurar quadros", subtitle: "Bucha, parafuso e furadeira", categoryID: "ferragens"),
        .init(id: "tomada", title: "Trocar tomada", subtitle: "Tomada, espelho e chave de teste", categoryID: "eletrica"),
        .init(id: "jardim", title: "Cuidar do jardim", subtitle: "Mangueira, terra e poda", categoryID: "jardim"),
    ]
}

#Preview {
    HomeView().environment(AvatarStore(persists: false)).environment(BackendStore()).environment(SnackbarCenter()).environment(OrderStore(persists: false)).environment(CartStore(persists: false)).environment(CatalogStore()).environment(AccountStore()).environment(AppRouter())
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
