import SwiftUI
import PhotosUI

/// Conta: tela principal só com o perfil e o menu. Cada opção abre a sua subtela,
/// para não juntar tudo numa tela só. Não é mais aba: abre pelo botão de usuário no topo da Início,
/// dentro da pilha de navegação dela.
struct AccountView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account
    @AppStorage("appearance") private var appearance: AppAppearance = .system
    @State private var isShowingWelcome = false
    @Environment(AvatarStore.self) private var avatar
    @Environment(SnackbarCenter.self) private var snackbar
    @State private var isChoosingPhoto = false
    @State private var isShowingLibrary = false
    @State private var isShowingCamera = false
    @State private var pickedItem: PhotosPickerItem?

    var body: some View {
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

    /// Foto (por enquanto, ícone de usuário), nome e contato. Sem login, convida a entrar.
    private var profileHeader: some View {
        VStack(spacing: Spacing.sm) {
            Button {
                isChoosingPhoto = true
            } label: {
                UserAvatar(size: 88)
                    .foregroundStyle(.secondary)
                    .overlay(alignment: .bottomTrailing) {
                        Circle().fill(Color.primary)
                            .frame(width: 28, height: 28)
                            .overlay { PhIcon("camera.fill", size: 14).foregroundStyle(Color(.systemBackground)) }
                            .overlay { Circle().strokeBorder(Color.canvas, lineWidth: 2) }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(avatar.image == nil ? "Adicionar foto" : "Trocar foto")
            .confirmationDialog("Foto do perfil", isPresented: $isChoosingPhoto) {
                Button("Escolher da galeria") { isShowingLibrary = true }
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Tirar foto") { isShowingCamera = true }
                }
                if avatar.image != nil {
                    Button("Remover foto", role: .destructive) {
                        avatar.remove()
                        Task { await backend.deleteAvatar() }
                    }
                }
            } message: {
                Text(backend.isLoggedIn ? "A foto fica guardada na sua conta." : "Sem sessão no servidor, a foto fica só neste iPhone.")
            }
            .photosPicker(isPresented: $isShowingLibrary, selection: $pickedItem, matching: .images)
            .fullScreenCover(isPresented: $isShowingCamera) {
                CameraPicker { image in savePhoto(image) }
                .ignoresSafeArea()
            }
            .onChange(of: pickedItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        savePhoto(image)
                    } else {
                        snackbar.show("Não deu para abrir essa foto", tone: .error)
                    }
                    pickedItem = nil
                }
            }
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

    /// Guarda no iPhone e, com sessão na API, manda para a nuvem.
    private func savePhoto(_ image: UIImage) {
        let jpeg = avatar.set(image)
        guard backend.isLoggedIn, let jpeg else {
            snackbar.show("Foto atualizada", tone: .success)
            return
        }
        Task {
            do {
                try await backend.uploadAvatar(jpeg)
                snackbar.show("Foto salva na sua conta", tone: .success)
            } catch {
                snackbar.show("Foto salva no iPhone, mas não deu para enviar à nuvem", tone: .error)
            }
        }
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

/// Servidor: escolhe entre as opções prontas (sem digitar) e toca em Conectar.
/// "Outro endereço" continua disponível para testes.
struct ServerSettingsView: View {
    @Environment(BackendStore.self) private var backend
    @Environment(CatalogStore.self) private var catalog
    @Environment(SnackbarCenter.self) private var snackbar
    @State private var choice: String = ""
    @State private var customURL = ""
    @State private var isConnecting = false
    @State private var isLoggingIn = false

    /// Opções prontas. String vazia = sem servidor (catálogo de teste no próprio app).
    static let presets: [(title: String, detail: String, url: String)] = [
        ("Zé Reboco na nuvem", "ze-reboco-api.ze-reboco-api.workers.dev", "https://ze-reboco-api.ze-reboco-api.workers.dev"),
        ("Catálogo de teste", "Sem servidor, pedidos simulados", ""),
    ]
    private static let customTag = "custom"

    private var targetURL: String {
        choice == Self.customTag ? customURL.trimmingCharacters(in: .whitespacesAndNewlines) : choice
    }

    var body: some View {
        Form {
            Section {
                ForEach(Self.presets, id: \.url) { preset in
                    optionRow(title: preset.title, detail: preset.detail, tag: preset.url)
                }
                optionRow(title: "Outro endereço", detail: "Para testes", tag: Self.customTag)
                if choice == Self.customTag {
                    TextField("https://…", text: $customURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            } header: {
                Text("Escolha o servidor")
            } footer: {
                Text(backend.isOnline
                     ? "Conectado agora: \(backend.baseURLString). Loja: \(catalog.storeName)."
                     : "Agora: catálogo de teste, sem servidor.")
            }

            Section {
                Button {
                    Task { await connect() }
                } label: {
                    HStack {
                        Spacer()
                        if isConnecting { ProgressView() } else { Text("Conectar") }
                        Spacer()
                    }
                }
                .brandProminentButton()
                .disabled(isConnecting || (choice == Self.customTag && targetURL.isEmpty))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if backend.isOnline {
                Section("Sessão") {
                    if backend.isLoggedIn {
                        LabeledContent("Sessão na API", value: backend.email ?? "")
                    } else {
                        Button {
                            isLoggingIn = true
                        } label: {
                            Label("Entrar na API com código (lojista)", ph: "envelope")
                        }
                    }
                }
            }
        }
        .navigationTitle("Servidor")
        .sheet(isPresented: $isLoggingIn) { LoginView() }
        .onAppear {
            let current = backend.baseURLString
            if Self.presets.contains(where: { $0.url == current }) {
                choice = current
            } else {
                choice = Self.customTag
                customURL = current
            }
        }
    }

    private func optionRow(title: String, detail: String, tag: String) -> some View {
        Button {
            choice = tag
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.inter(.body, .medium)).foregroundStyle(.primary)
                    Text(detail).font(.inter(.caption)).foregroundStyle(.secondary)
                }
                Spacer()
                if choice == tag {
                    PhIcon("checkmark", size: 16).foregroundStyle(Color.brandText)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choice == tag ? .isSelected : [])
    }

    private func connect() async {
        let url = targetURL
        backend.baseURLString = url
        guard backend.isOnline else {
            if url.isEmpty {
                // O RootView recarrega o catálogo sozinho quando o servidor muda.
                snackbar.show("Usando o catálogo de teste", tone: .success)
            } else {
                snackbar.show("Endereço inválido. Use https://…", tone: .error)
            }
            return
        }
        isConnecting = true
        defer { isConnecting = false }
        do {
            let count = try await backend.testConnection()
            snackbar.show("Conectado: \(count) categorias", tone: .success)
        } catch {
            snackbar.show((error as? LocalizedError)?.errorDescription ?? "Não foi possível conectar", tone: .error)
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
    NavigationStack { AccountView() }
        .environment(AccountStore())
        .environment(BackendStore())
        .environment(CatalogStore())
        .environment(AuthStore())
        .environment(SnackbarCenter())
        .environment(AvatarStore(persists: false))
}
