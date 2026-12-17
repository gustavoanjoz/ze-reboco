import SwiftUI

/// Aba Carrinho: itens, quantidades, resumo de valores e botão de finalizar.
struct CartView: View {
    @Environment(CartStore.self) private var cart
    @Environment(AppRouter.self) private var router
    @State private var isCheckingOut = false

    var body: some View {
        NavigationStack {
            Group {
                if cart.isEmpty {
                    ContentUnavailableView {
                        Label("Carrinho vazio", ph: "cart", size: 56)
                    } description: {
                        Text("Adicione produtos pelo Início ou pela Busca.")
                    } actions: {
                        Button("Ver produtos") { router.selectedTab = .home }
                            .brandProminentButton()
                    }
                } else {
                    itemsList
                }
            }
            .navigationTitle("Carrinho")
            .toolbar {
                if !cart.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Limpar", role: .destructive) { cart.clear() }
                    }
                }
            }
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
            .navigationDestination(for: StoreInfo.self) { StoreView(store: $0) }
            .sheet(isPresented: $isCheckingOut) {
                CheckoutView { order in router.showOrder(order.id) }
            }
        }
    }

    private var itemsList: some View {
        List {
            // De qual loja é este carrinho (marketplace: uma loja por pedido), com a foto dela.
            if let store = cart.store {
                Section {
                    NavigationLink(value: store) {
                        HStack(spacing: Spacing.md) {
                            StoreAvatar(store: store, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.name).font(.inter(.subheadline, .semibold)).lineLimit(1)
                                Text("Entrega em \(store.etaText)")
                                    .font(.inter(.caption))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            if cart.missingForFreeDeliveryCents > 0 {
                Section {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Label("Faltam \(Money.format(cents: cart.missingForFreeDeliveryCents)) para o frete grátis",
                              ph: "shippingbox")
                            .font(.inter(.subheadline))
                        if let freeFrom = cart.pricing.freeFromCents, freeFrom > 0 {
                            ProgressView(value: Double(min(cart.subtotalCents, freeFrom)), total: Double(freeFrom))
                                .tint(Color.success)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }

            Section("Itens") {
                ForEach(cart.items) { item in
                    CartItemRow(item: item)
                }
                .onDelete { cart.remove(atOffsets: $0) }
            }

            Section("Resumo") {
                LabeledContent("Subtotal", value: Money.format(cents: cart.subtotalCents))
                LabeledContent("Entrega",
                               value: cart.deliveryFeeCents == 0 ? "Grátis" : Money.format(cents: cart.deliveryFeeCents))
                LabeledContent {
                    Text(Money.format(cents: cart.totalCents)).font(.inter(.body, .bold))
                } label: {
                    Text("Total").font(.inter(.body, .bold))
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                isCheckingOut = true
            } label: {
                Text("Finalizar pedido · \(Money.format(cents: cart.totalCents))")
                    .frame(maxWidth: .infinity)
            }
            .brandProminentButton()
            .padding(Spacing.md)
            .bottomBarBackground()
        }
    }
}

private struct CartItemRow: View {
    @Environment(CartStore.self) private var cart
    let item: CartItem

    var body: some View {
        HStack(spacing: Spacing.md) {
            NavigationLink(value: item.product) {
                HStack(spacing: Spacing.md) {
                    ProductThumbnail(symbol: item.product.symbol, imageURL: item.product.imageURL, size: 48)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(item.product.name)
                            .lineLimit(2)
                        Text(Money.format(cents: item.totalCents))
                            .font(.inter(.subheadline, .semibold))
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            QuantityStepper(quantity: Binding(
                get: { item.quantity },
                set: { cart.setQuantity($0, for: item.product) }
            ), minimum: 0)
        }
    }
}

#Preview {
    CartView()
        .environment(CartStore.preview)
        .environment(CatalogStore())
        .environment(BackendStore())
        .environment(OrderStore(persists: false))
        .environment(AppRouter())
        .environment(AccountStore())
        .tint(.brand)
}

extension CartStore {
    /// Carrinho com itens, para previews.
    static var preview: CartStore {
        let cart = CartStore(persists: false)
        cart.add(SampleData.products[0], quantity: 2)
        cart.add(SampleData.products[4])
        return cart
    }
}
