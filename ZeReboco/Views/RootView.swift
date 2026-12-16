import SwiftUI

/// Navegação principal por abas, no padrão do iOS.
struct RootView: View {
    @Environment(CartStore.self) private var cart
    @Environment(AppRouter.self) private var router
    @Environment(OrderStore.self) private var orders
    @Environment(AccountStore.self) private var account
    @Environment(BackendStore.self) private var backend
    @Environment(CatalogStore.self) private var catalog
    /// O endereço é pedido uma vez, no primeiro uso. Depois só pela barra "Entregar em".
    @AppStorage("onboarding.askedAddress") private var askedAddress = false
    @State private var isAskingAddress = false
    /// Tela de entrada no primeiro uso (dá para pular com "Agora não").
    @AppStorage("onboarding.askedLogin") private var askedLogin = false
    @State private var isShowingWelcome = false
    @Environment(AuthStore.self) private var auth
    @Environment(SnackbarCenter.self) private var snackbar
    @Environment(AvatarStore.self) private var avatar
    @Environment(NetworkMonitor.self) private var network

    /// Recarrega o catálogo quando muda o servidor ou o endereço de entrega.
    private var catalogKey: String {
        "\(backend.baseURLString)|\(account.selectedAddress?.id.uuidString ?? "")"
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            Tab("Início", image: "ph-house-fill", value: AppTab.home) {
                HomeView()
                    .tint(.primary)
            }
            Tab("Carrinho", image: "ph-shopping-cart-fill", value: AppTab.cart) {
                CartView()
                    .tint(.primary)
            }
            .badge(cart.count)
            Tab("Pedidos", image: "ph-receipt-fill", value: AppTab.orders) {
                OrdersView()
                    .tint(.primary)
            }
            .badge(orders.activeOrders.count)
            // No iOS 26 a aba de busca fica separada, à direita da barra de vidro.
            Tab("Busca", image: "ph-magnifying-glass", value: AppTab.search, role: .search) {
                SearchView()
                    .tint(.primary)
            }
        }
        // Aba selecionada na cor da marca, no tom com contraste: #C73600 no claro (5,3:1 sobre branco)
        // e #FF6A33 no escuro. O conteúdo das abas continua com o tint neutro (.primary).
        .tint(.brandText)
        .minimizeTabBarOnScroll()
        .environment(\.reloadCatalog, { await reloadCatalog() })
        .offlineBanner(network)
        .snackbarHost(snackbar, raised: !network.isOnline)
        .onChange(of: network.reconnections) {
            snackbar.show("Internet de volta", tone: .success)
            // O que falhou sem internet é carregado de novo sozinho.
            if catalog.errorMessage != nil { Task { await reloadCatalog() } }
        }
        .fullScreenCover(isPresented: $isShowingWelcome, onDismiss: {
            askedLogin = true
            askAddressIfNeeded()
        }) {
            OnboardingView()
        }
        .sheet(isPresented: $isAskingAddress, onDismiss: { askedAddress = true }) {
            AddressFormView(isFirstUse: true)
        }
        .onAppear {
            if !askedLogin && !auth.isSignedIn {
                isShowingWelcome = true
            } else {
                askAddressIfNeeded()
            }
        }
        .task(id: catalogKey) { await reloadCatalog() }
        .task(id: backend.token) {
            if let client = backend.client, backend.isLoggedIn {
                await backend.refreshMe()
                await syncAvatar()
                await orders.resumeRemote(client: client)
            }
        }
    }

    /// Ao entrar: baixa a foto da conta se este iPhone não tem; se só o iPhone tem, envia.
    private func syncAvatar() async {
        if backend.hasRemoteAvatar {
            if avatar.image == nil, let data = await backend.downloadAvatar() { avatar.setDownloaded(data) }
        } else if let jpeg = avatar.jpegData {
            try? await backend.uploadAvatar(jpeg)
        }
    }

    private func askAddressIfNeeded() {
        if !askedAddress && account.addresses.isEmpty { isAskingAddress = true }
    }

    private func reloadCatalog() async {
        if let client = backend.client {
            await catalog.loadFromAPI(client, near: account.selectedAddress)
            await catalog.resetNearby(client)
        } else {
            catalog.useSample()
        }
        cart.defaultPricing = catalog.pricing
        // Marketplace: o carrinho guarda a loja dele e sobrevive à troca de endereço.
        // Só não dá para misturar catálogo de teste com servidor de verdade.
        let cartIsSample = cart.store.map(\.isSample) ?? (catalog.storeID == nil)
        if !cart.isEmpty && cartIsSample != (catalog.storeID == nil) { cart.clear() }
    }
}

#Preview {
    RootView()
        .environment(CartStore(persists: false))
        .environment(OrderStore(persists: false))
        .environment(AppRouter())
        .environment(AccountStore())
        .environment(BackendStore())
        .environment(CatalogStore())
        .environment(AuthStore())
        .environment(SnackbarCenter())
        .environment(AvatarStore(persists: false))
        .environment(NetworkMonitor.preview(online: false))
        .tint(.brand)
}
