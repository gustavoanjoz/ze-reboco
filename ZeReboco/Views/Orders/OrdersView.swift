import SwiftUI

/// Aba Pedidos: pedidos em andamento e anteriores.
struct OrdersView: View {
    @Environment(OrderStore.self) private var orders
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.ordersPath) {
            Group {
                if orders.orders.isEmpty {
                    ContentUnavailableView {
                        Label("Nenhum pedido ainda", systemImage: "shippingbox")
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
                Image(systemName: order.status.symbol)
                    .font(.title3)
                    .foregroundStyle(order.status.isFinished ? Color.secondary : Color.brand)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Pedido #\(order.number)")
                        .font(.inter(.headline, .semibold))
                    Text(order.status.title)
                        .font(.inter(.subheadline))
                        .foregroundStyle(order.status.isFinished ? Color.secondary : Color.brandText)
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
        .environment(CatalogStore())
        .tint(.brand)
}
