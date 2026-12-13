import SwiftUI

/// Aba Conta: tela principal só com o perfil e o menu. Cada opção abre a sua subtela,
/// para não juntar tudo numa tela só.
struct AccountView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account
    @AppStorage("appearance") private var appearance: AppAppearance = .system
    @State private var isShowingWelcome = false

    var body: some View {
        NavigationStack {
            List {
                Section { profileHeader }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                Section {
                    menuItem("Seus dados", symbol: "person.fill", detail: nil) { PersonalDataView() }
                    menuItem("Endereços", symbol: "mappin.circle.fill",
                             detail: account.addresses.isEmpty ? nil : "\(account.addresses.count)") { AddressesView() }
                    if backend.isMerchant {
                        menuItem("Minha loja", symbol: "storefront.fill", detail: nil) { MerchantOrdersView() }
                    }
                }

                Section {
                    menuItem("Aparência", symbol: "paintbrush.fill", detail: appearance.title) { AppearanceView() }
                    menuItem("Servidor", symbol: "wrench.and.screwdriver.fill",
                             detail: backend.isOnline ? "Conectado" : "Teste") { ServerSettingsView() }
                    menuItem("Sobre o app", symbol: "questionmark.circle", detail: nil) { AboutView() }
                }

                if auth.session != nil {
                    Section {
                        Button("Sair da conta", role: .destructive) {
                            auth.logout()
                            Task { await backend.logout() }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.canvas)
            .navigationTitle("Conta")
            .fullScreenCover(isPresented: $isShowingWelcome) { WelcomeView() }
        }
    }

    /// Foto (por enquanto, ícone de usuário), nome e contato. Sem login, convida a entrar.
    private var profileHeader: some View {
        VStack(spacing: Spacing.sm) {
            Circle()
                .fill(Color.surface)
                .frame(width: 80, height: 80)
                .overlay { PhIcon("person.fill", size: 36).foregroundStyle(.secondary) }
                .accessibilityHidden(true)
            if let session = auth.session {
                Text(session.name)
                    .font(.brand(.title2, .bold))
                Text(session.contact)
                    .font(.inter(.subheadline))
                    .foregroundStyle(.secondary)
            } else {
                Text("Você não entrou")
                    .font(.brand(.title2, .bold))
                Button("Entrar ou criar conta") { isShowingWelcome = true }
                    .brandProminentButton()
                    .padding(.top, Spacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.md)
    }

    private func menuItem(_ title: String, symbol: String, detail: String?,
                          @ViewBuilder destination: @escaping () -> some View) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: Spacing.md) {
                IconBadge(symbol: symbol, size: 36)
                Text(title).font(.inter(.body, .medium))
                Spacer()
                if let detail {
                    Text(detail).font(.inter(.subheadline)).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Subtelas

/// Nome, celular e e-mail.
struct PersonalDataView: View {
    @Environment(AccountStore.self) private var account
    @Environment(BackendStore.self) private var backend

    var body: some View {
        @Bindable var account = account
        Form {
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
            } footer: {
                Text(backend.isLoggedIn ? "Também ficam salvos na sua conta no servidor." : "Ficam guardados neste iPhone.")
            }
        }
        .navigationTitle("Seus dados")
    }
}

/// Endereços salvos: tocar edita, arrastar apaga.
struct AddressesView: View {
    @Environment(AccountStore.self) private var account
    @State private var editingAddress: Address?
    @State private var isAddingAddress = false

    var body: some View {
        List {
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
        .navigationTitle("Endereços")
        .sheet(isPresented: $isAddingAddress) { AddressFormView() }
        .sheet(item: $editingAddress) { AddressFormView(address: $0) }
    }
}

/// Claro, escuro ou automático.
struct AppearanceView: View {
    @AppStorage("appearance") private var appearance: AppAppearance = .system

    var body: some View {
        Form {
            Section {
                Picker("Aparência", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text("Automático segue o modo claro ou escuro do iPhone.")
            }
        }
        .navigationTitle("Aparência")
    }
}

/// Endereço da API e sessão de lojista (uso de teste).
struct ServerSettingsView: View {
    @Environment(BackendStore.self) private var backend
    @Environment(CatalogStore.self) private var catalog
    @State private var serverDraft = ""
    @State private var serverStatus: String?
    @State private var isLoggingIn = false

    var body: some View {
        Form {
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
            } footer: {
                Text(backend.isOnline
                     ? "Conectado à API. Catálogo da loja: \(catalog.storeName)."
                     : "Sem servidor: o app usa o catálogo de teste e pedidos simulados.")
            }
        }
        .navigationTitle("Servidor")
        .sheet(isPresented: $isLoggingIn) { LoginView() }
        .onAppear { serverDraft = backend.baseURLString }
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

/// Versão e catálogo em uso.
struct AboutView: View {
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        Form {
            LabeledContent("Versão", value: Bundle.main.appVersion)
            LabeledContent("Catálogo", value: catalog.storeID == nil ? "Teste (Okinalar Kodama)" : catalog.storeName)
        }
        .navigationTitle("Sobre o app")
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
