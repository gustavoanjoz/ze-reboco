import SwiftUI

@main
struct ZeRebocoApp: App {
    @State private var cart = CartStore()
    @State private var orders = OrderStore()
    @State private var router = AppRouter()
    @State private var account = AccountStore()
    @State private var backend = BackendStore()
    @State private var catalog = CatalogStore()
    @State private var auth = AuthStore()
    @State private var snackbar = SnackbarCenter()
    @State private var avatar = AvatarStore()
    @State private var network = NetworkMonitor()
    @AppStorage("appearance") private var appearance: AppAppearance = .system

    init() {
        AppFonts.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(cart)
                .environment(orders)
                .environment(router)
                .environment(account)
                .environment(backend)
                .environment(catalog)
                .environment(auth)
                .environment(snackbar)
                .environment(avatar)
                .environment(network)
                .font(.inter())
                // Acento neutro; o laranja entra só onde é pedido (regra 60-30-10).
                .tint(.primary)
                .preferredColorScheme(appearance.colorScheme)
        }
    }
}

// `Color.brand` (#FF4500) é gerado automaticamente pelo Xcode a partir de
// Assets.xcassets/Brand (ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS).
