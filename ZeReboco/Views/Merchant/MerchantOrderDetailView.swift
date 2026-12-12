import SwiftUI

/// Detalhe do pedido para a loja: itens para separar, endereço de entrega, pagamento e ações.
struct MerchantOrderDetailView: View {
    @Environment(BackendStore.self) private var backend
    let orderID: String
    /// Chamado depois de mudar o status, para a lista se atualizar.
    let onChange: () async -> Void

    @State private var order: MerchantOrderDetail?
    @State private var errorMessage: String?
    @State private var isBusy = false
    @State private var isConfirmingStop = false

    private var stage: MerchantStage { order.map { MerchantStage(rawValue: $0.status) ?? .unknown } ?? .unknown }

    var body: some View {
        List {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.inter(.subheadline))
                    .foregroundStyle(.secondary)
            }
            if let order {
                Section("Status") {
                    Label(stage.title, systemImage: stage.symbol)
                        .foregroundStyle(stage.isOpen ? Color.brandText : Color.secondary)
                }

                Section("Itens para separar") {
                    ForEach(order.items) { item in
                        LabeledContent {
                            Text(Money.format(cents: item.unitPriceCents * item.qty))
                        } label: {
                            Text("\(item.qty) \(item.unit) · \(item.name)")
                        }
                    }
                }

                Section("Entregar em") {
                    let a = order.deliveryAddress
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("\(a.street), \(a.number)" + (a.complement.map { $0.isEmpty ? "" : " · \($0)" } ?? ""))
                        Text("\(a.district) · \(a.city)/\(a.state) · CEP \(a.cep)")
                            .font(.inter(.footnote))
                            .foregroundStyle(.secondary)
                    }
                    .textSelection(.enabled)
                }

                Section("Pagamento na entrega") {
                    LabeledContent("Forma", value: PaymentMethod(apiValue: order.paymentMethod)?.title ?? order.paymentMethod)
                    if let change = order.changeForCents {
                        LabeledContent("Troco para", value: Money.format(cents: change))
                    }
                    LabeledContent("Subtotal", value: Money.format(cents: order.subtotalCents))
                    LabeledContent("Entrega", value: Money.format(cents: order.deliveryFeeCents))
                    LabeledContent {
                        Text(Money.format(cents: order.totalCents)).font(.inter(.body, .bold))
                    } label: {
                        Text("Total").font(.inter(.body, .bold))
                    }
                }

                if let notes = order.notes, !notes.isEmpty {
                    Section("Observações do cliente") { Text(notes) }
                }

                if let stop = stage.stop {
                    Section {
                        Button(stop.label, role: .destructive) { isConfirmingStop = true }
                            .disabled(isBusy)
                            .confirmationDialog(stop.label + "?", isPresented: $isConfirmingStop,
                                                titleVisibility: .visible) {
                                Button(stop.label, role: .destructive) { Task { await change(to: stop.stage) } }
                            } message: {
                                Text("O cliente vê o pedido como cancelado e o estoque volta para a loja.")
                            }
                    }
                }
            }
        }
        .navigationTitle(order.map { "Pedido \(String($0.id.suffix(6)).uppercased())" } ?? "Pedido")
        .navigationBarTitleDisplayMode(.inline)
        .overlay { if order == nil && errorMessage == nil { ProgressView() } }
        .refreshable { await load() }
        .task { await load() }
        .safeAreaInset(edge: .bottom) {
            if let next = stage.next {
                Button {
                    Task { await change(to: next.stage) }
                } label: {
                    Group {
                        if isBusy { ProgressView() } else { Text(next.label) }
                    }
                    .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .disabled(isBusy)
                .padding(Spacing.md)
                .bottomBarBackground()
            }
        }
    }

    private func load() async {
        do {
            order = try await backend.merchantOrderDetail(id: orderID)
            errorMessage = nil
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
        }
    }

    private func change(to stage: MerchantStage) async {
        isBusy = true
        defer { isBusy = false }
        do {
            try await backend.merchantSetStatus(orderID: orderID, to: stage)
            errorMessage = nil
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
        }
        await load()
        await onChange()
    }
}
