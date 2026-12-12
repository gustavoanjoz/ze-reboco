import SwiftUI

/// Acompanhamento de um pedido: etapas da entrega, itens e valores.
struct OrderDetailView: View {
    @Environment(OrderStore.self) private var orders
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CatalogStore.self) private var catalog
    let orderID: UUID

    var body: some View {
        if let order = orders.order(id: orderID) {
            List {
                Section {
                    if order.status == .canceled {
                        Label("Pedido cancelado", systemImage: OrderStatus.canceled.symbol)
                            .foregroundStyle(.red)
                    } else {
                        StatusTimeline(status: order.status)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: order.status)
                    }
                } header: {
                    Text(header(for: order))
                }

                if let storeName = order.storeName {
                    Section("Loja") {
                        Label(storeName, systemImage: "storefront")
                    }
                }

                Section("Entrega") {
                    Label(order.address, systemImage: "mappin.and.ellipse")
                    if !order.notes.isEmpty {
                        Label(order.notes, systemImage: "text.bubble")
                    }
                    Label(paymentText(for: order), systemImage: order.payment.symbol)
                }

                Section("Itens") {
                    ForEach(order.items) { item in
                        LabeledContent {
                            Text(Money.format(cents: item.totalCents))
                        } label: {
                            Text("\(item.quantity)× \(item.product.name)")
                        }
                    }
                }

                Section("Valores") {
                    LabeledContent("Subtotal", value: Money.format(cents: order.subtotalCents))
                    LabeledContent("Entrega",
                                   value: order.deliveryFeeCents == 0 ? "Grátis" : Money.format(cents: order.deliveryFeeCents))
                    LabeledContent {
                        Text(Money.format(cents: order.totalCents)).font(.inter(.body, .bold))
                    } label: {
                        Text("Total").font(.inter(.body, .bold))
                    }
                }
            }
            .navigationTitle("Pedido #\(order.number)")
            .navigationBarTitleDisplayMode(.inline)
            .sensoryFeedback(.success, trigger: order.status == .delivered)
        } else {
            ContentUnavailableView("Pedido não encontrado", systemImage: "questionmark.circle")
        }
    }

    private func header(for order: Order) -> String {
        switch order.status {
        case .delivered: "Entregue"
        case .canceled: "Cancelado"
        default: "Previsão: \(catalog.pricing.eta)"
        }
    }

    private func paymentText(for order: Order) -> String {
        var text = order.payment == .card ? order.payment.title : "\(order.payment.title) na entrega"
        if let change = order.changeForCents {
            text += " · troco para \(Money.format(cents: change))"
        }
        return text
    }
}

/// Linha do tempo vertical das etapas do pedido.
/// O estado não depende só da cor: etapas feitas têm ícone de check e a atual tem texto em negrito.
private struct StatusTimeline: View {
    let status: OrderStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(OrderStatus.steps, id: \.self) { step in
                HStack(alignment: .top, spacing: Spacing.md) {
                    VStack(spacing: 0) {
                        Image(systemName: icon(for: step))
                            .font(.title3)
                            .foregroundStyle(step <= status ? Color.brand : Color.secondary)
                            .frame(width: 28, height: 28)
                        if step != OrderStatus.steps.last {
                            Rectangle()
                                .fill(step < status ? Color.brand : Color(.separator))
                                .frame(width: 2, height: Spacing.lg)
                        }
                    }
                    Text(step.title)
                        .font(.inter(.body, step == status ? .semibold : .regular))
                        .foregroundStyle(step <= status ? Color.primary : Color.secondary)
                        .padding(.top, Spacing.xs)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(step.title)
                .accessibilityValue(step < status ? "Concluído" : step == status ? "Etapa atual" : "Pendente")
            }
        }
        .padding(.vertical, Spacing.sm)
    }

    private func icon(for step: OrderStatus) -> String {
        if step < status { return "checkmark.circle.fill" }
        if step == status { return step.symbol }
        return "circle"
    }
}
