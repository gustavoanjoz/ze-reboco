import SwiftUI

@main
struct ZeRebocoApp: App {
    @State private var cart = CartStore()
    @State private var orders = OrderStore()
    @State private var router = AppRouter()
    @State private var account = AccountStore()
    @State private var backend = BackendStore()
    @State private var catalog = CatalogStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(cart)
                .environment(orders)
                .environment(router)
                .environment(account)
                .environment(backend)
                .environment(catalog)
                .tint(.brand)
        }
    }
}

// `Color.brand` (#FF4500) é gerado automaticamente pelo Xcode a partir de
// Assets.xcassets/Brand (ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS).
