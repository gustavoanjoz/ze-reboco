import SwiftUI

/// Aba Conta: perfil, endereços salvos e informações do app.
struct AccountView: View {
    @Environment(AccountStore.self) private var account
    @Environment(BackendStore.self) private var backend
    @Environment(CatalogStore.self) private var catalog
    @State private var editingAddress: Address?
    @State private var isAddingAddress = false
    @State private var isLoggingIn = false
    @State private var serverDraft = ""
    @State private var serverStatus: String?

    var body: some View {
        @Bindable var account = account
        NavigationStack {
            Form {
                if backend.isOnline {
                    Section("Login") {
                        if backend.isLoggedIn {
                            LabeledContent("Conectado como", value: backend.email ?? "")
                            if backend.isMerchant {
                                NavigationLink {
                                    MerchantOrdersView()
                                } label: {
                                    Label("Minha loja", systemImage: "storefront.fill")
                                }
                            }
                            Button("Sair", role: .destructive) {
                                Task { await backend.logout() }
                            }
                        } else {
                            Button {
                                isLoggingIn = true
                            } label: {
                                Label("Entrar com e-mail", systemImage: "envelope")
                            }
                        }
                    }
                }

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
                    Text(backend.isLoggedIn ? "Também ficam salvos na sua conta no servidor." : "Ficam só neste iPhone até você entrar com o e-mail.")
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

                Section {
                    TextField("https://ze-reboco-api.conta.workers.dev", text: $serverDraft)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { applyServer() }
                    Button("Conectar") { applyServer() }
                        .disabled(serverDraft.trimmingCharacters(in: .whitespaces) == backend.baseURLString)
                    if backend.isOnline {
                        Button("Voltar para o catálogo de teste", role: .destructive) {
                            serverDraft = ""
                            applyServer()
                        }
                    }
                    if let serverStatus {
                        Text(serverStatus).font(.inter(.footnote)).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Servidor")
                } footer: {
                    Text(backend.isOnline
                         ? "Conectado à API. Catálogo da loja: \(catalog.storeName)."
                         : "Sem servidor: o app usa o catálogo de teste e pedidos simulados.")
                }

                Section("Sobre") {
                    LabeledContent("Versão", value: Bundle.main.appVersion)
                    LabeledContent("Catálogo", value: catalog.storeID == nil ? "Teste (Okinalar Kodama)" : catalog.storeName)
                }
            }
            .navigationTitle("Conta")
            .sheet(isPresented: $isAddingAddress) { AddressFormView() }
            .sheet(item: $editingAddress) { AddressFormView(address: $0) }
            .sheet(isPresented: $isLoggingIn) { LoginView() }
            .onAppear { serverDraft = backend.baseURLString }
        }
    }

    private func applyServer() {
        let trimmed = serverDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        backend.baseURLString = trimmed
        serverStatus = nil
        guard backend.isOnline else {
            serverStatus = trimmed.isEmpty ? nil : "Endereço inválido. Use https://…"
            return
        }
        Task {
            do {
                let count = try await backend.testConnection()
                serverStatus = "Servidor respondeu: \(count) categorias."
            } catch {
                serverStatus = (error as? LocalizedError)?.errorDescription
            }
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
    AccountView()
        .environment(AccountStore())
        .environment(BackendStore())
        .environment(CatalogStore())
}
