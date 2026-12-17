import SwiftUI

/// Finalizar pedido: endereço, pagamento e resumo. Abre como sheet a partir do carrinho.
struct CheckoutView: View {
    @Environment(CartStore.self) private var cart
    @Environment(OrderStore.self) private var orders
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    /// Chamado com o pedido criado, para o carrinho levar ao acompanhamento.
    var onPlaced: (Order) -> Void

    @State private var notes = ""
    @State private var isAddingAddress = false
    @State private var payment: PaymentMethod = .pix
    @State private var needsChange = false
    @State private var changeFor = ""
    @FocusState private var focusedField: Field?

    private enum Field { case notes, change }
    private var changeForCents: Int? {
        guard payment == .cash, needsChange else { return nil }
        let digits = changeFor.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(digits) else { return nil }
        return Int((value * 100).rounded())
    }
    private var changeError: String? {
        guard payment == .cash, needsChange, !changeFor.isEmpty else { return nil }
        guard let cents = changeForCents else { return "Digite um valor, por exemplo 200." }
        return cents < cart.totalCents ? "O troco precisa ser maior que o total." : nil
    }
    private var canPlace: Bool {
        !cart.isEmpty && account.selectedAddress != nil && changeError == nil
            && !(payment == .cash && needsChange && changeForCents == nil)
    }

    var body: some View {
        NavigationStack {
            Form {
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
                            Label("Adicionar endereço", systemImage: "plus")
                        }
                    }
                    TextField("Observações para o entregador (opcional)", text: $notes, axis: .vertical)
                        .focused($focusedField, equals: .notes)
                } header: {
                    Text("Endereço de entrega")
                } footer: {
                    Label("Entrega em \(SampleData.deliveryETA)", systemImage: "clock")
                }

                Section {
                    Picker("Forma de pagamento", selection: $payment) {
                        ForEach(PaymentMethod.allCases) { method in
                            Label(method.title, systemImage: method.symbol).tag(method)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()

                    if payment == .cash {
                        Toggle("Precisa de troco?", isOn: $needsChange)
                        if needsChange {
                            TextField("Troco para quanto? (R$)", text: $changeFor)
                                .keyboardType(.decimalPad)
                                .focused($focusedField, equals: .change)
                        }
                    }
                } header: {
                    Text("Pagamento na entrega")
                } footer: {
                    if let changeError {
                        Label(changeError, systemImage: "exclamationmark.circle")
                            .foregroundStyle(.red)
                    }
                }

                Section("Resumo") {
                    LabeledContent("Itens", value: "\(cart.count)")
                    LabeledContent("Subtotal", value: Money.format(cents: cart.subtotalCents))
                    LabeledContent("Entrega",
                                   value: cart.deliveryFeeCents == 0 ? "Grátis" : Money.format(cents: cart.deliveryFeeCents))
                    LabeledContent {
                        Text(Money.format(cents: cart.totalCents)).bold()
                    } label: {
                        Text("Total").bold()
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
                    Text("Fazer pedido · \(Money.format(cents: cart.totalCents))")
                        .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .disabled(!canPlace)
                .padding(Spacing.md)
                .bottomBarBackground()
            }
            .sheet(isPresented: $isAddingAddress) { AddressFormView() }
        }
    }

    private func placeOrder() {
        guard let address = account.selectedAddress else { return }
        let order = orders.place(
            items: cart.items,
            address: address.formatted,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            payment: payment,
            changeForCents: changeForCents,
            deliveryFeeCents: cart.deliveryFeeCents
        )
        cart.clear()
        dismiss()
        onPlaced(order)
    }
}

#Preview {
    CheckoutView { _ in }
        .environment(CartStore.preview)
        .environment(OrderStore(persists: false))
        .environment(AccountStore())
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
                Label("Adicionar endereço", systemImage: "plus")
            }
        }
        .navigationTitle("Entregar em")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isAddingAddress) { AddressFormView() }
    }
}
