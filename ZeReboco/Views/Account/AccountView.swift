import SwiftUI

/// Aba Conta: perfil, endereços salvos e informações do app.
struct AccountView: View {
    @Environment(AccountStore.self) private var account
    @State private var editingAddress: Address?
    @State private var isAddingAddress = false

    var body: some View {
        @Bindable var account = account
        NavigationStack {
            Form {
                Section {
                    TextField("Nome", text: $account.profile.name)
                        .textContentType(.name)
                    TextField("Celular", text: $account.profile.phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                    TextField("E-mail", text: $account.profile.email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Seus dados")
                } footer: {
                    Text("Ficam só neste iPhone por enquanto. O login por e-mail chega com o backend.")
                }

                Section("Endereços") {
                    ForEach(account.addresses) { address in
                        Button {
                            editingAddress = address
                        } label: {
                            AddressRow(address: address, isSelected: address.id == account.selectedAddress?.id)
                                .foregroundStyle(.primary)
                        }
                    }
                    .onDelete { account.delete(atOffsets: $0) }

                    Button {
                        isAddingAddress = true
                    } label: {
                        Label("Adicionar endereço", systemImage: "plus")
                    }
                }

                Section("Sobre") {
                    LabeledContent("Versão", value: Bundle.main.appVersion)
                    LabeledContent("Catálogo", value: "Teste (Okinalar Kodama)")
                }
            }
            .navigationTitle("Conta")
            .sheet(isPresented: $isAddingAddress) { AddressFormView() }
            .sheet(item: $editingAddress) { AddressFormView(address: $0) }
        }
    }
}

extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

#Preview {
    AccountView().environment(AccountStore())
}
