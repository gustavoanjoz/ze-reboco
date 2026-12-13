import SwiftUI

/// Formulário de endereço: localização atual ou CEP (ViaCEP), tipo de local, ponto de referência
/// e quem recebe. Abre como sheet. No primeiro uso aparece como "Onde vamos entregar?".
struct AddressFormView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var address: Address
    @State private var cepError: String?
    @State private var locationError: String?
    @State private var isLookingUp = false
    @State private var isLocating = false
    @State private var someoneElseReceives: Bool
    @FocusState private var focused: Field?

    private enum Field { case cep, street, number, complement, neighborhood, city, reference, recipientName, recipientPhone }

    private let isNew: Bool
    private let isFirstUse: Bool

    init(address: Address? = nil, isFirstUse: Bool = false) {
        _address = State(initialValue: address ?? Address())
        _someoneElseReceives = State(initialValue: !(address?.recipientName.isEmpty ?? true))
        isNew = address == nil
        self.isFirstUse = isFirstUse
    }

    var body: some View {
        NavigationStack {
            Form {
                if isNew {
                    Section {
                        Button {
                            useCurrentLocation()
                        } label: {
                            HStack {
                                Label("Usar minha localização", ph: "location.fill")
                                    .font(.inter(.body, .semibold))
                                Spacer()
                                if isLocating { ProgressView() }
                            }
                        }
                        .disabled(isLocating)
                    } footer: {
                        if let locationError {
                            Label(locationError, ph: "exclamationmark.circle").foregroundStyle(Color.danger)
                        } else {
                            Text("Preenchemos a rua e o bairro. Confira o número antes de salvar.")
                        }
                    }
                }

                Section {
                    Picker("Tipo de local", selection: $address.placeType) {
                        ForEach(PlaceType.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    if address.placeType == .obra {
                        Text("Em obra, diga no ponto de referência onde o entregador deve chegar (portão, caçamba, mestre de obras).")
                    }
                }

                Section {
                    HStack {
                        TextField("CEP", text: $address.cep)
                            .keyboardType(.numberPad)
                            .textContentType(.postalCode)
                            .focused($focused, equals: .cep)
                            .mask(.cep, $address.cep)
                            .onChange(of: address.cep) { old, new in
                                if focused == .cep, CEPService.digits(new).count == 8, old != new { lookUpCEP() }
                            }
                        if isLookingUp { ProgressView() }
                    }
                } header: {
                    Text("CEP")
                } footer: {
                    if let cepError {
                        Label(cepError, ph: "exclamationmark.circle").foregroundStyle(Color.danger)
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
                    HStack {
                        TextField("Cidade", text: $address.city)
                            .textContentType(.addressCity)
                            .focused($focused, equals: .city)
                        TextField("UF", text: $address.state)
                            .textContentType(.addressState)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .frame(width: 44)
                            .mask(.uf, $address.state)
                    }
                    TextField("Ponto de referência (opcional)", text: $address.reference, axis: .vertical)
                        .focused($focused, equals: .reference)
                }

                Section {
                    Toggle("Outra pessoa vai receber", isOn: $someoneElseReceives.animation())
                        .tint(Color.success)
                    if someoneElseReceives {
                        TextField("Nome de quem recebe", text: $address.recipientName)
                            .textContentType(.name)
                            .focused($focused, equals: .recipientName)
                        TextField("Celular de quem recebe", text: $address.recipientPhone)
                            .keyboardType(.phonePad)
                            .textContentType(.telephoneNumber)
                            .focused($focused, equals: .recipientPhone)
                            .mask(.phone, $address.recipientPhone)
                    }
                } header: {
                    Text("Quem recebe")
                } footer: {
                    Text(someoneElseReceives
                         ? "O entregador liga para esse número se precisar."
                         : "Você recebe. Útil desligar quando o pedido vai para o pedreiro ou para a obra.")
                }
            }
            .navigationTitle(isFirstUse ? "Onde vamos entregar?" : (isNew ? "Novo endereço" : "Editar endereço"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFirstUse ? "Agora não" : "Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") { save() }
                        .disabled(!address.isValid)
                }
            }
            .interactiveDismissDisabled(isFirstUse && address.isValid)
        }
    }

    private func save() {
        var saved = address
        saved.label = saved.placeType.title
        if !someoneElseReceives {
            saved.recipientName = ""
            saved.recipientPhone = ""
        }
        // Endereço editado é recriado no servidor no próximo pedido.
        if !isNew { saved.remoteID = nil }
        account.save(saved)
        dismiss()
    }

    private func useCurrentLocation() {
        locationError = nil
        isLocating = true
        Task {
            defer { isLocating = false }
            do {
                address = try await LocationService.currentAddress(base: address)
                cepError = nil
                focused = .number
            } catch {
                locationError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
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
                // CEP digitado muda a posição: a coordenada é recalculada no pedido.
                address.lat = nil
                address.lng = nil
                focused = .number
            } catch {
                cepError = error.localizedDescription
            }
        }
    }
}

#Preview {
    AddressFormView(isFirstUse: true).environment(AccountStore())
}
