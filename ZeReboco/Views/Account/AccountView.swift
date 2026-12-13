import SwiftUI

/// Aba Conta: perfil, endereços salvos e informações do app.
struct AccountView: View {
    @Environment(AccountStore.self) private var account
    @Environment(BackendStore.self) private var backend
    @Environment(CatalogStore.self) private var catalog
    @State private var editingAddress: Address?
    @State private var isAddingAddress = false
    @State private var isLoggingIn = false
    @State private var isShowingWelcome = false
    @Environment(AuthStore.self) private var auth
    @AppStorage("appearance") private var appearance: AppAppearance = .system
    @State private var serverDraft = ""
    @State private var serverStatus: String?

    var body: some View {
        @Bindable var account = account
        NavigationStack {
            Form {
                Section("Sua conta") {
                    if let session = auth.session {
                        LabeledContent(session.name, value: session.contact)
                        Button("Sair", role: .destructive) {
                            auth.logout()
                            Task { await backend.logout() }
                        }
                    } else {
                        Button {
                            isShowingWelcome = true
                        } label: {
                            Label("Entrar ou criar conta", ph: "person.crop.circle.fill")
                        }
                    }
                }

                if backend.isMerchant {
                    Section {
                        NavigationLink {
                            MerchantOrdersView()
                        } label: {
                            Label("Minha loja", ph: "storefront.fill")
                        }
                    }
                }

                Section {
                    TextField("Nome", text: $account.profile.name)
                        .textContentType(.name)
                    TextField("Celular", text: $account.profile.phone)
                        .keyboardType(.phonePad)
                        .mask(.phone, $account.profile.phone)
                        .textContentType(.telephoneNumber)
                    TextField("E-mail", text: $account.profile.email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Seus dados")
                } footer: {
                    Text(backend.isLoggedIn ? "Também ficam salvos na sua conta no servidor." : "Ficam guardados neste iPhone.")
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
                        Label("Adicionar endereço", ph: "plus")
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
                        if backend.isLoggedIn {
                            LabeledContent("Sessão na API", value: backend.email ?? "")
                        } else {
                            Button {
                                isLoggingIn = true
                            } label: {
                                Label("Entrar na API com código (lojista)", ph: "envelope")
                            }
                        }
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

                Section {
                    Picker("Aparência", selection: $appearance) {
                        ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Aparência")
                } footer: {
                    Text("Automático segue o modo claro ou escuro do iPhone.")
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
            .fullScreenCover(isPresented: $isShowingWelcome) { WelcomeView() }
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
        .environment(AuthStore())
}
