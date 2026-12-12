import SwiftUI

/// Acompanhamento de um pedido: prazo prometido, etapas, avaliação, problemas, itens e valores.
struct OrderDetailView: View {
    @Environment(OrderStore.self) private var orders
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CatalogStore.self) private var catalog
    @Environment(BackendStore.self) private var backend
    let orderID: UUID

    @State private var isReporting = false
    @State private var errorMessage: String?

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

                if order.status == .delivered {
                    Section {
                        RatingRow(rating: order.rating) { rate(order, $0) }
                    } header: {
                        Text("Como foi a entrega?")
                    } footer: {
                        if order.rating != nil { Text("Obrigado! A loja recebe sua nota.") }
                    }
                }

                if order.status >= .onTheWay && order.status != .canceled {
                    Section {
                        Button {
                            isReporting = true
                        } label: {
                            Label("Reportar problema", systemImage: "exclamationmark.bubble")
                        }
                    } footer: {
                        if let issues = order.reportedIssues, !issues.isEmpty {
                            Text("Reportado: \(issues.map(\.title).joined(separator: ", ")). A loja vai analisar.")
                        }
                    }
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
                    if let substitution = order.substitution {
                        Label("Se faltar item: \(substitution.title.lowercased())", systemImage: substitution.symbol)
                    }
                    if let vehicle = order.vehicle {
                        Label(vehicle.title, systemImage: vehicle.symbol)
                    }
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
            .sheet(isPresented: $isReporting) {
                ReportIssueView(order: order) { kind, productID, text in
                    try await orders.reportIssue(order.id, kind: kind, productID: productID,
                                                 description: text, client: backend.client)
                }
            }
            .alert("Não deu para enviar", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        } else {
            ContentUnavailableView("Pedido não encontrado", systemImage: "questionmark.circle")
        }
    }

    private func header(for order: Order) -> String {
        switch order.status {
        case .delivered: "Entregue"
        case .canceled: "Cancelado"
        default:
            if let promisedAt = order.promisedAt {
                "Chega até \(DeliveryTime.clock(promisedAt))"
            } else {
                "Previsão: \(catalog.pricing.eta)"
            }
        }
    }

    private func rate(_ order: Order, _ rating: Int) {
        Task {
            do {
                try await orders.rate(order.id, rating: rating, client: backend.client)
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Tente de novo em instantes."
            }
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

/// Avaliação de 1 toque: 5 estrelas, cada uma um botão de 44 pt.
private struct RatingRow: View {
    let rating: Int?
    let onRate: (Int) -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(1...5, id: \.self) { value in
                Button {
                    onRate(value)
                } label: {
                    Image(systemName: value <= (rating ?? 0) ? "star.fill" : "star")
                        .font(.title2)
                        .foregroundStyle(value <= (rating ?? 0) ? Color.brand : Color.secondary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(value == 1 ? "1 estrela" : "\(value) estrelas")
                .accessibilityAddTraits(value == rating ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: rating)
    }
}

/// Formulário de "Reportar problema": tipo, item (opcional) e descrição.
private struct ReportIssueView: View {
    let order: Order
    let send: @MainActor (IssueKind, String?, String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var kind: IssueKind = .missingItem
    @State private var productID: String?
    @State private var text = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    private var needsItem: Bool { [.missingItem, .wrongItem, .damaged].contains(kind) }

    var body: some View {
        NavigationStack {
            Form {
                Picker("O que aconteceu?", selection: $kind) {
                    ForEach(IssueKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)

                if needsItem {
                    Picker("Qual item?", selection: $productID) {
                        Text("Não sei / vários").tag(String?.none)
                        ForEach(order.items) { item in
                            Text(item.product.name).lineLimit(2).tag(String?.some(item.product.id))
                        }
                    }
                }

                Section {
                    TextField("Conte o que houve (opcional)", text: $text, axis: .vertical)
                        .lineLimit(3...6)
                } footer: {
                    Text("Envio de foto chega quando o armazenamento de imagens estiver ligado.")
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Reportar problema")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSending {
                        ProgressView()
                    } else {
                        Button("Enviar", action: submit)
                    }
                }
            }
        }
    }

    private func submit() {
        isSending = true
        errorMessage = nil
        Task {
            defer { isSending = false }
            do {
                try await send(kind, needsItem ? productID : nil,
                               text.trimmingCharacters(in: .whitespacesAndNewlines))
                dismiss()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Tente de novo em instantes."
            }
        }
    }
}
