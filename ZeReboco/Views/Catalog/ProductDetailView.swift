import SwiftUI

/// Tela de produto, com seletor de quantidade e botão fixo de adicionar ao carrinho.
struct ProductDetailView: View {
    @Environment(SnackbarCenter.self) private var snackbar
    @Environment(AppRouter.self) private var router
    @Environment(CartStore.self) private var cart
    @Environment(CatalogStore.self) private var catalog
    @State private var quantity = 1
    @State private var addedCount = 0
    @State private var isAskingNewCart = false

    private var store: StoreInfo { catalog.storeInfo(for: product) }

    let product: Product

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                ProductThumbnail(symbol: product.symbol, imageURL: product.imageURL, size: 280)
                    .frame(maxWidth: .infinity)
                    .padding(.top)

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    if let category = catalog.category(for: product) {
                        Text(category.name.uppercased())
                            .font(.inter(.caption, .semibold))
                            .foregroundStyle(Color.brandText)
                    }
                    Text(product.name)
                        .font(.brand(.title2, .extraBold))
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                        PriceText(cents: product.priceCents, style: .title, weight: .bold)
                        Text("por \(product.unit)")
                            .font(.inter(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                    if cart.quantity(of: product) > 0 {
                        Label("\(cart.quantity(of: product)) no carrinho", ph: "cart.fill")
                            .font(.inter(.subheadline, .semibold))
                            .foregroundStyle(Color.brandText)
                    }
                }

                if !product.detail.isEmpty {
                    Text(product.detail)
                        .font(.inter(.body))
                        .foregroundStyle(.secondary)
                }

                GroupBox {
                    LabeledContent {
                        Text(store.etaText)
                    } label: {
                        Label("Entrega", ph: "clock")
                    }
                    Divider()
                    // Toque para ver a loja e o resto do que ela vende.
                    NavigationLink(value: store) {
                        HStack(spacing: Spacing.sm) {
                            Label("Vendido por", ph: "storefront")
                            Spacer()
                            StoreAvatar(name: store.name, colorHex: store.brandColorHex, size: 22)
                            Text(store.name).lineLimit(1)
                            PhIcon("chevron.right", size: 12).foregroundStyle(.tertiary)
                        }
                        .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Spacing.md)
        }
        .navigationBarTitleDisplayMode(.inline)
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
                    .frame(maxWidth: .infinity)
            }
            .brandProminentButton()
        }
        .padding(Spacing.md)
        .bottomBarBackground()
        .sensoryFeedback(.success, trigger: addedCount)
    }
}

#Preview {
    NavigationStack {
        ProductDetailView(product: SampleData.products[0])
    }
    .environment(CartStore(persists: false)).environment(CatalogStore())
    .environment(SnackbarCenter()).environment(AppRouter())
}
