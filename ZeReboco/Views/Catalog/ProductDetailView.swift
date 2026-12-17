import SwiftUI

/// Tela de produto no padrão dos apps de delivery atuais:
/// - foto em largura total colada no topo (atrás da barra de status), que estica ao puxar para baixo
///   e anda mais devagar que o conteúdo ao rolar (paralaxe);
/// - conteúdo numa "folha" que sobe por cima da foto, com a borda de cima curvada;
/// - nome do produto aparece na barra só depois que o título da folha sai da tela;
/// - barra fixa embaixo com quantidade e "Adicionar · total";
/// - "Combina com": outros produtos da mesma categoria, para completar o pedido.
struct ProductDetailView: View {
    @Environment(SnackbarCenter.self) private var snackbar
    @Environment(AppRouter.self) private var router
    @Environment(CartStore.self) private var cart
    @Environment(CatalogStore.self) private var catalog
    @State private var quantity = 1
    @State private var addedCount = 0
    @State private var isAskingNewCart = false
    @State private var isDescriptionExpanded = false
    /// Quanto a tela já rolou (para mostrar o nome na barra e esticar a foto).
    @State private var scrollOffset: CGFloat = 0

    let product: Product

    private var store: StoreInfo { catalog.storeInfo(for: product) }
    private var category: Category? { catalog.category(for: product) }
    private var inCart: Int { cart.quantity(of: product) }

    /// Altura da foto abaixo da barra: quadrada, até 55% da tela (iPhone pequeno ainda mostra o preço).
    private func heroHeight(width: CGFloat, screenHeight: CGFloat) -> CGFloat {
        min(width, screenHeight * 0.55)
    }

    /// A folha sobe 28 pt por cima da foto.
    private let sheetOverlap: CGFloat = 28

    /// Tamanho da tela e altura da barra de status + navegação, lidos antes de ignorar a área segura.
    @State private var screenSize: CGSize = .zero
    @State private var topInset: CGFloat = 0

    private var hero: CGFloat {
        guard screenSize.width > 0 else { return 360 }
        return heroHeight(width: screenSize.width, screenHeight: screenSize.height) + topInset
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                heroImage(height: hero, topInset: topInset)
                content
                    .padding(.top, Spacing.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                            .fill(Color.canvas)
                            .shadow(color: .black.opacity(0.08), radius: 12, y: -4)
                            // Fundo continua até o fim da tela quando o conteúdo é curto.
                            .padding(.bottom, -400)
                    }
                    .padding(.top, -sheetOverlap)
            }
        }
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, offset in
            scrollOffset = offset
        }
        // A foto vai até a borda de cima da tela, atrás da barra de status e dos botões.
        .ignoresSafeArea(.container, edges: .top)
        .background(Color.canvas)
        .onGeometryChange(for: EdgeInsetsAndSize.self) { geo in
            EdgeInsetsAndSize(top: geo.safeAreaInsets.top, size: geo.size)
        } action: { value in
            topInset = value.top
            screenSize = value.size
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(product.name)
                    .font(.inter(.headline))
                    .lineLimit(1)
                    .opacity(showsTitle(hero: hero) ? 1 : 0)
                    .animation(.easeOut(duration: 0.2), value: showsTitle(hero: hero))
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareText) {
                    Label("Compartilhar", systemImage: "square.and.arrow.up")
                }
            }
        }
        // Barra sem fundo nem linha sobre a foto; ganha fundo quando o título aparece.
        .toolbarBackgroundVisibility(showsTitle(hero: hero) ? .visible : .hidden, for: .navigationBar)
        .hidesTopScrollEdge(!showsTitle(hero: hero))
        .navigationBarTitleDisplayMode(.inline)
        // Sem a barra de abas aqui: ela flutuava por cima da barra de compra.
        .toolbarVisibility(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) { addToCartBar }
        // Marketplace: um carrinho é de uma loja só.
        .confirmationDialog("Começar um carrinho novo?", isPresented: $isAskingNewCart, titleVisibility: .visible) {
            Button("Limpar e adicionar", role: .destructive) {
                cart.clear()
                addToCart()
            }
            Button("Manter o carrinho atual", role: .cancel) {}
        } message: {
            Text("Seu carrinho tem itens de \(cart.store?.name ?? "outra loja"). Cada pedido é de uma loja só; para adicionar de \(store.name), os itens atuais saem.")
        }
    }

    private func showsTitle(hero: CGFloat) -> Bool {
        scrollOffset > hero - sheetOverlap + 40
    }

    private var shareText: String {
        "\(product.name) por \(product.formattedPrice) na \(store.name), no Zé Reboco."
    }

    // MARK: Foto

    /// Foto em largura total. Puxando para baixo, estica (cresce pelo topo); rolando para cima,
    /// sobe na metade da velocidade.
    private func heroImage(height: CGFloat, topInset: CGFloat) -> some View {
        GeometryReader { geo in
            let minY = geo.frame(in: .scrollView).minY
            let stretch = max(0, minY)
            ZStack {
                Color.white
                if let url = product.imageURL {
                    RemoteImage(url: url, points: geo.size.width) { image in
                        image.scaledToFit()
                    } placeholder: {
                        ProgressView().tint(.gray)
                    } failure: {
                        heroSymbol
                    }
                    .padding(.horizontal, Spacing.xl)
                    // Começa logo abaixo da barra de status; os botões de vidro ficam por cima da foto.
                    .padding(.top, max(Spacing.xl, topInset * 0.6))
                    .padding(.bottom, sheetOverlap + Spacing.md)
                } else {
                    heroSymbol
                }
            }
            .frame(width: geo.size.width, height: height + stretch)
            .clipped()
            .offset(y: minY > 0 ? -minY : -minY * 0.5)
        }
        .frame(height: height)
        .accessibilityLabel("Foto de \(product.name)")
    }

    private var heroSymbol: some View {
        ZStack {
            Color(.tertiarySystemFill)
            PhIcon(product.symbol, size: 96)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Conteúdo (folha)

    private var content: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            header
            storeCard
            if !product.detail.isEmpty { description }
            relatedSection
        }
        .padding(.bottom, Spacing.lg)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if let category {
                Text(category.name.uppercased())
                    .font(.inter(.caption, .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Color.brandText)
            }
            Text(product.name)
                .font(.brand(.title2, .extraBold))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                PriceText(cents: product.priceCents, style: .title, weight: .bold)
                Text("por \(product.unit)")
                    .font(.inter(.subheadline))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if inCart > 0 {
                    Label("\(inCart) no carrinho", ph: "cart.fill", size: 14)
                        .font(.inter(.footnote, .semibold))
                        .foregroundStyle(Color.success)
                        .padding(.horizontal, Spacing.sm)
                        .padding(.vertical, Spacing.xs)
                        .background(Color.success.opacity(0.12), in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.snappy, value: inCart)
        }
        .padding(.horizontal, Spacing.md)
    }

    /// Quem vende, prazo e frete num cartão só; toque abre a loja.
    private var storeCard: some View {
        NavigationLink(value: store) {
            HStack(spacing: Spacing.md) {
                StoreAvatar(store: store, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.name)
                        .font(.inter(.subheadline, .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    HStack(spacing: Spacing.sm) {
                        Label(store.etaText, ph: "clock", size: 12)
                        Label(store.deliveryFeeCents == 0 ? "Entrega grátis" : Money.format(cents: store.deliveryFeeCents),
                              ph: "bicycle", size: 12)
                    }
                    .font(.inter(.caption))
                    .foregroundStyle(.secondary)
                    .labelStyle(CompactLabelStyle())
                }
                Spacer(minLength: 0)
                PhIcon("chevron.right", size: 13).foregroundStyle(.tertiary)
            }
            .card()
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.md)
        .accessibilityHint("Abre a loja")
    }

    /// Descrição com "Ler mais" quando é longa.
    private var description: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Sobre o produto")
                .font(.brand(.headline))
            Text(product.detail)
                .font(.inter(.body))
                .foregroundStyle(.secondary)
                .lineLimit(isDescriptionExpanded ? nil : 4)
                .fixedSize(horizontal: false, vertical: true)
            if product.detail.count > 180 {
                Button(isDescriptionExpanded ? "Ler menos" : "Ler mais") {
                    withAnimation(.snappy) { isDescriptionExpanded.toggle() }
                }
                .font(.inter(.subheadline, .semibold))
                .foregroundStyle(Color.brandText)
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    /// Outros produtos da mesma categoria e da mesma loja (já carregados; não faz pedido extra).
    @ViewBuilder
    private var relatedSection: some View {
        let related = Array(catalog.products
            .filter { $0.categoryID == product.categoryID && $0.id != product.id && $0.storeID == product.storeID }
            .prefix(8))
        if !related.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Combina com")
                    .font(.brand(.headline))
                    .padding(.horizontal, Spacing.md)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: Spacing.md) {
                        ForEach(related) { item in
                            NavigationLink(value: item) { ProductCard(product: item) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }
        }
    }

    // MARK: Comprar

    private func addToCart() {
        cart.add(product, quantity: quantity, from: store)
        snackbar.show(quantity == 1 ? "Adicionado ao carrinho" : "\(quantity) adicionados ao carrinho",
                      tone: .success, actionTitle: "Ver carrinho") { router.selectedTab = .cart }
        addedCount += 1
        quantity = 1
    }

    private var addToCartBar: some View {
        HStack(spacing: Spacing.md) {
            QuantityStepper(quantity: $quantity)
            Button {
                if cart.conflicts(with: store) {
                    isAskingNewCart = true
                } else {
                    addToCart()
                }
            } label: {
                Text("Adicionar · \(Money.format(cents: product.priceCents * quantity))")
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
            }
            .brandProminentButton()
            .animation(.snappy, value: quantity)
        }
        .padding(Spacing.md)
        .bottomBarBackground()
        .sensoryFeedback(.success, trigger: addedCount)
    }
}

private struct EdgeInsetsAndSize: Equatable {
    var top: CGFloat
    var size: CGSize
}

private extension View {
    /// iOS 26: esconde o efeito de borda (desfoque/linha) do topo enquanto a barra está sobre a foto.
    @ViewBuilder
    func hidesTopScrollEdge(_ hidden: Bool) -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(hidden, for: .top)
        } else {
            self
        }
    }
}

/// Ícone pequeno colado ao texto (linha de prazo e frete).
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon
            configuration.title
        }
    }
}

#Preview {
    NavigationStack {
        ProductDetailView(product: SampleData.products[0])
    }
    .environment(CartStore(persists: false)).environment(CatalogStore())
    .environment(SnackbarCenter()).environment(AppRouter())
}
