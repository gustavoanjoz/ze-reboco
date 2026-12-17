import SwiftUI

/// Formulário de endereço, com busca pelo CEP (ViaCEP). Abre como sheet.
struct AddressFormView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var address: Address
    @State private var cepError: String?
    @State private var isLookingUp = false
    @FocusState private var focused: Field?

    private enum Field { case cep, street, number, complement, neighborhood, city }

    private let isNew: Bool

    init(address: Address? = nil) {
        _address = State(initialValue: address ?? Address())
        isNew = address == nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Tipo", selection: $address.label) {
                        ForEach(Address.labelSuggestions, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    HStack {
                        TextField("CEP", text: $address.cep)
                            .keyboardType(.numberPad)
                            .textContentType(.postalCode)
                            .focused($focused, equals: .cep)
                            .onChange(of: address.cep) { _, new in
                                if CEPService.digits(new).count == 8 { lookUpCEP() }
                            }
                        if isLookingUp { ProgressView() }
                    }
                } header: {
                    Text("CEP")
                } footer: {
                    if let cepError {
                        Label(cepError, systemImage: "exclamationmark.circle").foregroundStyle(.red)
                    } else {
                        Text("Digite o CEP para preencher a rua e o bairro.")
                    }
                }

                Section("Endereço") {
                    TextField("Rua", text: $address.street)
                        .textContentType(.streetAddressLine1)
                        .focused($focused, equals: .street)
                    TextField("Número", text: $address.number)
                        .keyboardType(.numbersAndPunctuation)
                        .focused($focused, equals: .number)
                    TextField("Complemento (opcional)", text: $address.complement)
                        .textContentType(.streetAddressLine2)
                        .focused($focused, equals: .complement)
                    TextField("Bairro", text: $address.neighborhood)
                        .focused($focused, equals: .neighborhood)
                    TextField("Cidade", text: $address.city)
                        .textContentType(.addressCity)
                        .focused($focused, equals: .city)
                }
            }
            .navigationTitle(isNew ? "Novo endereço" : "Editar endereço")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        account.save(address)
                        dismiss()
                    }
                    .disabled(!address.isValid)
                }
            }
            .onAppear { if isNew { focused = .cep } }
        }
    }

    private func lookUpCEP() {
        cepError = nil
        isLookingUp = true
        Task {
            defer { isLookingUp = false }
            do {
                let result = try await CEPService.lookup(address.cep)
                address.street = result.logradouro
                address.neighborhood = result.bairro
                address.city = result.localidade
                address.state = result.uf
                focused = .number
            } catch {
                cepError = error.localizedDescription
            }
        }
    }
}

#Preview {
    AddressFormView().environment(AccountStore())
}
