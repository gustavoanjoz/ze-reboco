import SwiftUI

/// Aba Pedidos: pedidos em andamento e anteriores.
struct OrdersView: View {
    @Environment(OrderStore.self) private var orders
    @Environment(AppRouter.self) private var router
    @Environment(BackendStore.self) private var backend

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.ordersPath) {
            Group {
                if orders.orders.isEmpty {
                    ContentUnavailableView {
                        Label("Nenhum pedido ainda", ph: "shippingbox", size: 56)
                    } description: {
                        Text("Seus pedidos aparecem aqui para você acompanhar a entrega.")
                    } actions: {
                        Button("Ver produtos") { router.selectedTab = .home }
                            .brandProminentButton()
                    }
                } else {
                    List {
                        if !orders.activeOrders.isEmpty {
                            Section("Em andamento") {
                                ForEach(orders.activeOrders) { OrderRow(order: $0) }
                            }
                        }
                        if !orders.pastOrders.isEmpty {
                            Section("Anteriores") {
                                ForEach(orders.pastOrders) { OrderRow(order: $0) }
                            }
                        }
                    }
                }
            }
            .refreshable {
                if let client = backend.client, backend.isLoggedIn {
                    await orders.resumeRemote(client: client)
                }
            }
            .navigationTitle("Pedidos")
            .navigationDestination(for: UUID.self) { OrderDetailView(orderID: $0) }
        }
    }
}

private struct OrderRow: View {
    let order: Order

    var body: some View {
        NavigationLink(value: order.id) {
            HStack(spacing: Spacing.md) {
                IconBadge(symbol: order.status.symbol, tone: order.status.tone)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Pedido #\(order.number)")
                        .font(.inter(.headline, .semibold))
                    Text(order.status.title)
                        .font(.inter(.subheadline))
                        .foregroundStyle(order.status.tone == .brand ? Color.brandText : order.status.tone)
                    Text("\(order.itemCount) \(order.itemCount == 1 ? "item" : "itens") · \(Money.format(cents: order.totalCents))")
                        .font(.inter(.footnote))
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview {
    OrdersView()
        .environment(OrderStore(persists: false))
        .environment(AppRouter())
        .environment(BackendStore())
        .environment(CatalogStore())
        .tint(.brand)
}
