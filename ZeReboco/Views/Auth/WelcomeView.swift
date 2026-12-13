import SwiftUI

/// Entrada no padrão "Continuar com": Apple, Google ou e-mail/celular.
/// Com e-mail ou celular, o app pergunta ao servidor se a conta existe:
/// existe → pede a senha; não existe → segue para o cadastro (código, nome, senha).
/// Aparece no primeiro uso (com "Agora não") e pela Conta.
struct WelcomeView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account
    @Environment(AvatarStore.self) private var avatar
    @Environment(\.dismiss) private var dismiss

    private enum Step { case choose, identifier, password }

    @State private var step: Step
    @State private var identifier = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isWorking = false
    @State private var isGoogleWorking = false
    @State private var google = GoogleSignIn()
    @State private var isSigningUp = false
    @State private var isForgotPassword = false
    @FocusState private var focused: Field?

    private enum Field { case identifier, password }

    /// `startWithSignUp` (botão "Criar conta" da abertura): já abre no campo de e-mail ou celular.
    init(startWithSignUp: Bool = false) {
        _step = State(initialValue: startWithSignUp ? .identifier : .choose)
    }

    var body: some View {
        NavigationStack {
            BottomAnchoredScroll {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    header.padding(.bottom, Spacing.sm)
                    switch step {
                    case .choose: chooseContent
                    case .identifier: identifierContent
                    case .password: passwordContent
                    }
                    if let errorMessage {
                        Label(errorMessage, ph: "exclamationmark.circle")
                            .font(.inter(.subheadline))
                            .foregroundStyle(Color.danger)
                    }
                }
                .padding(Spacing.md)
                .animation(.snappy, value: step)
            }
            .background(Color.canvas)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if step == .choose {
                        Button("Fechar") { dismiss() }
                    } else {
                        Button("Voltar") { goBack() }
                    }
                }
            }
            .navigationDestination(isPresented: $isSigningUp) {
                SignUpView(initialContact: identifier, skipContactStep: true) { dismiss() }
            }
            .alert("Esqueci minha senha", isPresented: $isForgotPassword) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("A troca de senha por código chega numa próxima versão.")
            }
        }
    }

    // MARK: Etapas

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title).font(.brand(.largeTitle, .extraBold))
            Text(subtitle).font(.inter(.subheadline)).foregroundStyle(.secondary)
        }
    }

    private var title: String {
        switch step {
        case .choose: "Entre ou crie sua conta"
        case .identifier: "Qual é o seu e-mail ou celular?"
        case .password: "Que bom ver você"
        }
    }

    private var subtitle: String {
        switch step {
        case .choose: "Escolha como quer continuar. Se ainda não tiver conta, a gente cria na hora."
        case .identifier: "Se você já tem conta, pedimos a senha. Se não, criamos uma."
        case .password: "Digite a senha da conta \(identifier)."
        }
    }

    @ViewBuilder private var chooseContent: some View {
        SocialLoginButtons(isWorking: isGoogleWorking, onGoogle: googleLogin)
        Button {
            step = .identifier
            focused = .identifier
        } label: {
            Label("Continuar com e-mail ou celular", ph: "envelope")
                .font(.inter(.body, .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(.primary)
                .background(Color.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        Text("Teste: usuário admin, senha 123456.")
            .font(.inter(.footnote))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var identifierContent: some View {
        TextField("E-mail ou celular com DDD", text: $identifier)
            .textContentType(.username)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focused, equals: .identifier)
            .submitLabel(.continue)
            .onSubmit(checkAccount)
            .mask(.emailOrPhone, $identifier)
            .fieldStyle()
        Button(action: checkAccount) {
            Group { if isWorking { ProgressView() } else { Text("Continuar") } }
                .frame(maxWidth: .infinity)
        }
        .brandProminentButton()
        .disabled(isWorking || identifier.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    @ViewBuilder private var passwordContent: some View {
        // Campo de usuário escondido para o preenchimento automático de senhas do iPhone.
        TextField("", text: .constant(identifier))
            .textContentType(.username)
            .frame(height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        SecureField("Senha", text: $password)
            .textContentType(.password)
            .focused($focused, equals: .password)
            .submitLabel(.go)
            .onSubmit(login)
            .fieldStyle()
        Button("Esqueci minha senha") { isForgotPassword = true }
            .font(.inter(.subheadline, .semibold))
            .foregroundStyle(Color.brandText)
        Button(action: login) {
            Group { if isWorking { ProgressView() } else { Text("Entrar") } }
                .frame(maxWidth: .infinity)
        }
        .brandProminentButton()
        .disabled(isWorking || password.isEmpty)
    }

    // MARK: Ações

    private func goBack() {
        errorMessage = nil
        switch step {
        case .choose: break
        case .identifier: step = .choose
        case .password:
            password = ""
            step = .identifier
            focused = .identifier
        }
    }

    /// Existe conta? No servidor quando conectado; senão, nas contas deste iPhone.
    private func checkAccount() {
        errorMessage = nil
        let typed = identifier.trimmingCharacters(in: .whitespaces)
        if typed.lowercased() == TestCredentials.user {
            step = .password
            focused = .password
            return
        }
        guard let contact = Contact(typed) else {
            errorMessage = AuthStore.AuthError.invalidIdentifier.errorDescription
            return
        }
        isWorking = true
        Task {
            defer { isWorking = false }
            var exists = auth.accountExists(for: typed)
            if backend.isOnline {
                do {
                    exists = try await backend.lookup(identifier: contact.serverIdentifier) || exists
                } catch {
                    errorMessage = (error as? LocalizedError)?.errorDescription
                    return
                }
            }
            if exists {
                step = .password
                focused = .password
            } else {
                isSigningUp = true
            }
        }
    }

    private func login() {
        errorMessage = nil
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let typed = identifier.trimmingCharacters(in: .whitespaces)
                let session: AuthStore.Session
                if TestCredentials.matches(identifier: typed, password: password) || !backend.isOnline {
                    session = try auth.login(identifier: typed, password: password)
                    await backend.silentTestLogin(email: session.email)
                } else if let contact = Contact(typed) {
                    session = try await serverLogin(contact: contact, typed: typed)
                } else {
                    throw AuthStore.AuthError.invalidIdentifier
                }
                account.adopt(session)
                await backend.syncProfile(account.profile)
                dismiss()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription
            }
        }
    }

    /// "Continuar com Google": a tela segura do iPhone abre o Google, a API confere o token e
    /// entra (ou cria a conta pelo e-mail). Se a conta ainda não tem foto, usa a do Google.
    private func googleLogin() {
        errorMessage = nil
        isGoogleWorking = true
        Task {
            defer { isGoogleWorking = false }
            do {
                let profile = try await google.signIn()
                guard backend.isOnline else { throw APIError.network }
                try await backend.googleLogin(idToken: profile.idToken)
                let user = backend.serverUser
                let name = (user?.name).flatMap { $0.isEmpty ? nil : $0 } ?? profile.name
                let session = auth.adoptServer(name: name, email: user?.email ?? profile.email,
                                               phone: user?.phone ?? "")
                account.adopt(session)
                await backend.syncProfile(account.profile)
                await adoptGooglePicture(profile.pictureURL)
                dismiss()
            } catch GoogleSignIn.GoogleError.cancelled {
                // A pessoa fechou a tela do Google: nada a dizer.
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription
                    ?? "Não deu para entrar com o Google. Tente de novo."
            }
        }
    }

    /// Foto do Google vira a foto do perfil só quando a conta ainda não tem uma.
    private func adoptGooglePicture(_ url: URL?) async {
        if backend.hasRemoteAvatar {
            if let data = await backend.downloadAvatar() { avatar.setDownloaded(data) }
            return
        }
        guard avatar.image == nil, let url,
              let download = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: download.0),
              let jpeg = avatar.set(image) else { return }
        try? await backend.uploadAvatar(jpeg)
    }

    /// Login com senha no servidor. Conta criada antes, só neste iPhone, ainda entra pela senha local
    /// e tem a senha levada para o servidor.
    private func serverLogin(contact: Contact, typed: String) async throws -> AuthStore.Session {
        do {
            try await backend.passwordLogin(identifier: contact.serverIdentifier, password: password)
            let user = backend.serverUser
            return auth.adoptServer(name: user?.name ?? "", email: user?.email ?? backend.email ?? "",
                                    phone: user?.phone ?? "")
        } catch APIError.server(status: 401, let code) {
            guard let local = try? auth.login(identifier: typed, password: password) else {
                throw APIError.server(status: 401, code: code)
            }
            await backend.silentTestLogin(email: local.email)
            try? await backend.setPassword(password, name: local.name, phone: local.phone.isEmpty ? nil : local.phone)
            return local
        }
    }
}

extension View {
    /// Campo de texto grande, no estilo das telas de entrada.
    func fieldStyle() -> some View {
        font(.inter(.body))
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 50)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.field))
    }
}

extension AccountStore {
    /// Copia nome, e-mail e celular da conta para "Seus dados" (sem apagar o que já foi digitado).
    func adopt(_ session: AuthStore.Session) {
        if !session.isTestAdmin || profile.name.isEmpty { profile.name = session.name }
        if !session.email.isEmpty { profile.email = session.email }
        if !session.phone.isEmpty { profile.phone = Contact.formatPhone(session.phone) }
    }
}
