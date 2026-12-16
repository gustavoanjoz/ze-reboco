import SwiftUI

/// Finalizar pedido: prazo, endereço, substituição, pagamento e resumo. Abre como sheet a partir do carrinho.
struct CheckoutView: View {
    @Environment(CartStore.self) private var cart
    @Environment(OrderStore.self) private var orders
    @Environment(AccountStore.self) private var account
    @Environment(BackendStore.self) private var backend
    @Environment(CatalogStore.self) private var catalog
    @Environment(NetworkMonitor.self) private var network
    @Environment(\.dismiss) private var dismiss

    /// Chamado com o pedido criado, para o carrinho levar ao acompanhamento.
    var onPlaced: (Order) -> Void

    @State private var notes = ""
    @State private var isAddingAddress = false
    @State private var isPlacing = false
    /// A internet caiu ao enviar e nem deu para conferir: o botão vira "Conferir pedido"
    /// (nunca reenvia às cegas, para não criar pedido duplicado).
    @State private var pendingCheck: OrderStore.PendingOrderCheck?
    @State private var errorMessage: String?
    @State private var payment: PaymentMethod = .pix
    @State private var needsChange = false
    @State private var changeFor = ""
    @State private var substitution: SubstitutionPolicy = .call
    /// Cotação do servidor (só online e com login): prazo, veículo, taxa e problemas.
    @State private var quote: APIQuote?
    @State private var quoteError: String?
    @FocusState private var focusedField: Field?

    private enum Field { case notes, change }
    private var changeForCents: Int? {
        guard payment == .cash, needsChange else { return nil }
        return Mask.cents(fromMoney: changeFor)
    }
    private var changeError: String? {
        guard payment == .cash, needsChange, !changeFor.isEmpty else { return nil }
        guard let cents = changeForCents else { return "Digite o valor da nota, por exemplo R$ 200,00." }
        return cents < totalCents ? "O troco precisa ser maior que o total." : nil
    }
    private var canPlace: Bool {
        !cart.isEmpty && account.selectedAddress != nil && changeError == nil && !isPlacing
            && cart.missingForMinimumCents == 0 && !(backend.isOnline && !backend.isLoggedIn)
            && !(payment == .cash && needsChange && changeForCents == nil)
            && (quote?.problems.isEmpty ?? true)
            && !(backend.isOnline && !network.isOnline)
    }

    /// Muda quando algo que altera a cotação muda: itens, endereço ou login.
    private struct QuoteKey: Equatable {
        let items: [String]
        let addressID: UUID?
        let canQuote: Bool
    }
    private var quoteKey: QuoteKey {
        QuoteKey(items: cart.items.map { "\($0.product.id)x\($0.quantity)" },
                 addressID: account.selectedAddress?.id,
                 canQuote: backend.isOnline && backend.isLoggedIn && (cart.store?.id ?? catalog.storeID) != nil)
    }

    private var deliveryFeeCents: Int { quote?.deliveryFeeCents ?? cart.deliveryFeeCents }
    private var totalCents: Int { quote?.totalCents ?? cart.totalCents }

    /// "Chega até": o do servidor ou, offline, o fim da faixa de prazo da loja a partir de agora.
    private var promisedAt: Date? {
        if backend.isOnline { return quote?.promisedDate }
        return DeliveryTime.offlinePromise(eta: cart.pricing.eta)
    }

    private var placeButtonTitle: String {
        if backend.isOnline && !network.isOnline { return "Sem internet para pedir" }
        if pendingCheck != nil { return "Conferir pedido" }
        if let promisedAt {
            return "Pedir · chega até \(DeliveryTime.clock(promisedAt)) · \(Money.format(cents: totalCents))"
        }
        return "Fazer pedido · \(Money.format(cents: totalCents))"
    }

    var body: some View {
        NavigationStack {
            Form {
                deliveryPromiseSection

                Section {
                    if let address = account.selectedAddress {
                        NavigationLink {
                            AddressPickerView()
                        } label: {
                            AddressRow(address: address)
                        }
                    } else {
                        Button {
                            isAddingAddress = true
                        } label: {
                            Label("Adicionar endereço", ph: "plus")
                        }
                    }
                    TextField("Observações para o entregador (opcional)", text: $notes, axis: .vertical)
                        .focused($focusedField, equals: .notes)
                } header: {
                    Text("Endereço de entrega")
                } footer: {
                    if backend.isOnline && !backend.isLoggedIn {
                        Label("Entre com seu e-mail na aba Conta para fazer pedidos.", ph: "person.crop.circle.badge.exclamationmark")
                            .foregroundStyle(Color.danger)
                    } else if cart.missingForMinimumCents > 0 {
                        Label("Faltam \(Money.format(cents: cart.missingForMinimumCents)) para o pedido mínimo da loja.", ph: "exclamationmark.circle")
                            .foregroundStyle(Color.danger)
                    } else {
                        Label("\(cart.store?.name ?? catalog.storeName) · entrega em \(cart.pricing.eta)", ph: "clock")
                    }
                }

                Section {
                    Picker("Se faltar algum item", selection: $substitution) {
                        ForEach(SubstitutionPolicy.allCases) { policy in
                            Label {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(policy.title)
                                    Text(policy.detail)
                                        .font(.inter(.caption))
                                        .foregroundStyle(.secondary)
                                }
                            } icon: {
                                PhIcon(policy.symbol)
                            }
                            .tag(policy)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("Se faltar algum item")
                }

                Section {
                    Picker("Forma de pagamento", selection: $payment) {
                        ForEach(PaymentMethod.allCases) { method in
                            Label(method.title, ph: method.symbol).tag(method)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()

                    if payment == .cash {
                        Toggle("Precisa de troco?", isOn: $needsChange)
                            .tint(Color.success)
                        if needsChange {
                            TextField("Troco para quanto?", text: $changeFor, prompt: Text("R$ 0,00"))
                                .keyboardType(.numberPad)
                                .mask(.money, $changeFor)
                                .focused($focusedField, equals: .change)
                        }
                    }
                } header: {
                    Text("Pagamento na entrega")
                } footer: {
                    if let changeError {
                        Label(changeError, ph: "exclamationmark.circle")
                            .foregroundStyle(Color.danger)
                    }
                }

                Section("Resumo") {
                    LabeledContent("Itens", value: "\(cart.count)")
                    LabeledContent("Subtotal", value: Money.format(cents: cart.subtotalCents))
                    LabeledContent("Entrega",
                                   value: deliveryFeeCents == 0 ? "Grátis" : Money.format(cents: deliveryFeeCents))
                    LabeledContent {
                        Text(Money.format(cents: totalCents)).font(.inter(.body, .bold))
                    } label: {
                        Text("Total").font(.inter(.body, .bold))
                    }
                }
            }
            .navigationTitle("Finalizar pedido")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { focusedField = nil }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: placeOrder) {
                    Group {
                        if isPlacing {
                            ProgressView()
                        } else {
                            Text(placeButtonTitle)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .disabled(!canPlace)
                .padding(Spacing.md)
                .bottomBarBackground()
            }
            .sheet(isPresented: $isAddingAddress) { AddressFormView() }
            .task(id: quoteKey) { await refreshQuote() }
            .alert("Não deu para fazer o pedido", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    /// Prazo no topo: "Chega até 14:40", veículo e o que fazer se atrasar.
    @ViewBuilder
    private var deliveryPromiseSection: some View {
        Section {
            if let promisedAt {
                Label {
                    Text("Chega até \(DeliveryTime.clock(promisedAt))")
                        .font(.brand(.title3))
                } icon: {
                    PhIcon("clock.badge.checkmark.fill")
                        .foregroundStyle(Color.brand)
                }
                .accessibilityLabel("Chega até \(DeliveryTime.clock(promisedAt))")
            } else if quoteKey.canQuote && account.selectedAddress != nil && quoteError == nil {
                LabeledContent("Calculando o prazo") { ProgressView() }
            } else {
                Label("Entrega em \(cart.pricing.eta)", ph: "clock")
            }
            if let vehicle = quote?.deliveryVehicle {
                Label(vehicle.title, ph: vehicle.symbol)
                    .foregroundStyle(.secondary)
            }
            ForEach(quote?.problems ?? [], id: \.self) { problem in
                Label(DeliveryTime.problemMessage(problem), ph: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.danger)
            }
            if let quoteError {
                Label(quoteError, ph: "exclamationmark.circle")
                    .foregroundStyle(Color.danger)
            }
        } footer: {
            Text("Se passar do horário, use \"Reportar problema\" no pedido. A loja vê na hora.")
        }
    }

    /// Pede a cotação ao servidor sempre que itens, endereço ou login mudam.
    private func refreshQuote() async {
        quoteError = nil
        guard quoteKey.canQuote, !cart.isEmpty, let address = account.selectedAddress,
              let storeID = cart.store?.id ?? catalog.storeID, let client = backend.client else {
            quote = nil
            return
        }
        do {
            let remoteAddress = try await backend.ensureRemote(address)
            if remoteAddress != address { account.save(remoteAddress) }
            guard let addressID = remoteAddress.remoteID else { return }
            quote = try await orders.quote(items: cart.items, addressID: addressID, storeID: storeID, client: client)
        } catch {
            if Task.isCancelled { return }
            quote = nil
            quoteError = (error as? LocalizedError)?.errorDescription ?? "Não deu para calcular o prazo."
        }
    }

    private func placeOrder() {
        guard let address = account.selectedAddress else { return }
        if backend.isOnline {
            placeRemoteOrder(address: address)
            return
        }
        let order = orders.place(
            items: cart.items,
            address: address.formatted,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            payment: payment,
            changeForCents: changeForCents,
            deliveryFeeCents: cart.deliveryFeeCents,
            substitution: substitution,
            promisedAt: promisedAt
        )
        cart.clear()
        dismiss()
        onPlaced(order)
    }

    /// Pedido de verdade na API: garante o endereço no servidor e cria o pedido.
    /// Se a internet cair no meio, o OrderStore confere no servidor se o pedido chegou;
    /// se nem isso der, guarda `pendingCheck` e o próximo toque só confere.
    private func placeRemoteOrder(address: Address) {
        if let pendingCheck {
            verifyPendingOrder(pendingCheck, address: address)
            return
        }
        isPlacing = true
        let startedAt = Date()
        let items = cart.items
        Task {
            defer { isPlacing = false }
            do {
                guard let storeID = cart.store?.id ?? catalog.storeID, let client = backend.client else {
                    throw APIError.noStore
                }
                let remoteAddress = try await backend.ensureRemote(address)
                if remoteAddress != address { account.save(remoteAddress) }
                let order = try await orders.placeRemote(
                    items: cart.items,
                    address: remoteAddress,
                    notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                    payment: payment,
                    changeForCents: changeForCents,
                    substitution: substitution,
                    storeID: storeID,
                    storeName: cart.store?.name ?? catalog.storeName,
                    client: client
                )
                cart.clear()
                dismiss()
                onPlaced(order)
            } catch is OrderStore.OrderCheckError {
                pendingCheck = .init(storeID: cart.store?.id ?? catalog.storeID ?? "", items: items, startedAt: startedAt)
                errorMessage = OrderStore.OrderCheckError.uncertain.errorDescription
            } catch let error as APIError where error.isConnectivity {
                // Conferido no servidor: o pedido não foi criado.
                errorMessage = "\(error.errorDescription ?? "") Seu pedido não foi feito, pode tentar de novo."
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Tente de novo em instantes."
            }
        }
    }

    /// "Conferir pedido": procura no servidor o pedido que pode ter sido criado sem resposta.
    private func verifyPendingOrder(_ check: OrderStore.PendingOrderCheck, address: Address) {
        guard let client = backend.client else { return }
        isPlacing = true
        Task {
            defer { isPlacing = false }
            do {
                if let found = try await orders.findPlaced(check, client: client) {
                    let order = orders.adopt(
                        found, items: check.items, address: account.selectedAddress ?? address,
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines), payment: payment,
                        changeForCents: changeForCents, substitution: substitution,
                        storeName: cart.store?.name ?? catalog.storeName, client: client)
                    pendingCheck = nil
                    cart.clear()
                    dismiss()
                    onPlaced(order)
                } else {
                    pendingCheck = nil
                    errorMessage = "Conferimos: o pedido não chegou à loja. Pode pedir de novo."
                }
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Tente de novo em instantes."
            }
        }
    }
}

#Preview {
    CheckoutView { _ in }
        .environment(CartStore.preview)
        .environment(OrderStore(persists: false))
        .environment(AccountStore())
        .environment(BackendStore())
        .environment(CatalogStore())
        .environment(NetworkMonitor.preview(online: true))
        .tint(.brand)
}

/// Escolha do endereço de entrega entre os salvos.
private struct AddressPickerView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var isAddingAddress = false

    var body: some View {
        List {
            ForEach(account.addresses) { address in
                Button {
                    account.selectedAddressID = address.id
                    dismiss()
                } label: {
                    AddressRow(address: address, isSelected: address.id == account.selectedAddress?.id)
                        .foregroundStyle(.primary)
                }
            }
            Button {
                isAddingAddress = true
            } label: {
                Label("Adicionar endereço", ph: "plus")
            }
        }
        .navigationTitle("Entregar em")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isAddingAddress) { AddressFormView() }
    }
}
