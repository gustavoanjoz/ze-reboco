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

    /// Recarrega o catálogo quando muda o servidor ou o endereço de entrega.
    private var catalogKey: String {
        "\(backend.baseURLString)|\(account.selectedAddress?.id.uuidString ?? "")"
    }

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            Tab("Início", systemImage: "house.fill", value: AppTab.home) {
                HomeView()
            }
            Tab("Carrinho", systemImage: "cart.fill", value: AppTab.cart) {
                CartView()
            }
            .badge(cart.count)
            Tab("Pedidos", systemImage: "list.bullet.rectangle.fill", value: AppTab.orders) {
                OrdersView()
            }
            .badge(orders.activeOrders.count)
            Tab("Conta", systemImage: "person.crop.circle.fill", value: AppTab.account) {
                AccountView()
            }
            // No iOS 26 a aba de busca fica separada, à direita da barra de vidro.
            Tab("Busca", systemImage: "magnifyingglass", value: AppTab.search, role: .search) {
                SearchView()
            }
        }
        .minimizeTabBarOnScroll()
        .sheet(isPresented: $isAskingAddress, onDismiss: { askedAddress = true }) {
            AddressFormView(isFirstUse: true)
        }
        .onAppear {
            if !askedAddress && account.addresses.isEmpty { isAskingAddress = true }
        }
        .task(id: catalogKey) { await reloadCatalog() }
        .task(id: backend.token) {
            if let client = backend.client, backend.isLoggedIn {
                await backend.refreshMe()
                await orders.resumeRemote(client: client)
            }
        }
    }

    private func reloadCatalog() async {
        let previousStore = catalog.storeID
        if let client = backend.client {
            await catalog.loadFromAPI(client, near: account.selectedAddress)
        } else {
            catalog.useSample()
        }
        cart.pricing = catalog.pricing
        // Itens de outra loja (ou do catálogo de teste) não podem ir para o pedido.
        if catalog.storeID != previousStore {
            let ids = Set(catalog.products.map(\.id))
            if cart.items.contains(where: { !ids.contains($0.product.id) }) { cart.clear() }
        }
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
        .tint(.brand)
}
