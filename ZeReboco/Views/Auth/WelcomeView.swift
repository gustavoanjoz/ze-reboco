import SwiftUI

/// Tela de entrada: Apple e Google (lugar reservado), e-mail ou celular com senha, e "Criar conta".
/// Aparece no primeiro uso (com "Agora não") e pela aba Conta.
struct WelcomeView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var identifier = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isWorking = false
    @State private var isSigningUp = false
    @State private var isForgotPassword = false
    @FocusState private var focused: Field?

    private enum Field { case identifier, password }

    var body: some View {
        NavigationStack {
            BottomAnchoredScroll {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Zé Reboco")
                            .font(.brand(.largeTitle, .extraBold))
                            .foregroundStyle(Color.brandText)
                        Text("Material de construção na sua porta em minutos.")
                            .font(.inter(.title3, .medium))
                    }
                    .padding(.top, Spacing.lg)

                    SocialLoginButtons()

                    HStack {
                        Rectangle().fill(Color(.separator)).frame(height: 1)
                        Text("ou").font(.inter(.footnote)).foregroundStyle(.secondary)
                        Rectangle().fill(Color(.separator)).frame(height: 1)
                    }

                    VStack(spacing: Spacing.sm) {
                        TextField("E-mail ou celular", text: $identifier)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focused, equals: .identifier)
                            .submitLabel(.next)
                            .onSubmit { focused = .password }
                            .mask(.emailOrPhone, $identifier)
                            .fieldStyle()
                        SecureField("Senha", text: $password)
                            .textContentType(.password)
                            .focused($focused, equals: .password)
                            .submitLabel(.go)
                            .onSubmit(login)
                            .fieldStyle()
                    }

                    if let errorMessage {
                        Label(errorMessage, ph: "exclamationmark.circle")
                            .font(.inter(.subheadline))
                            .foregroundStyle(.red)
                    }

                    Button(action: login) {
                        Group {
                            if isWorking { ProgressView() } else { Text("Entrar") }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .brandProminentButton()
                    .disabled(isWorking || identifier.isEmpty || password.isEmpty)

                    HStack {
                        Button("Esqueci minha senha") { isForgotPassword = true }
                        Spacer()
                        Button("Criar conta") { isSigningUp = true }
                            .font(.inter(.body, .semibold))
                    }
                    .font(.inter(.subheadline))
                    .foregroundStyle(Color.brandText)

                    Text("Teste: usuário admin, senha 123456.")
                        .font(.inter(.footnote))
                        .foregroundStyle(.secondary)
                }
                .padding(Spacing.md)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Agora não") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $isSigningUp) {
                SignUpView(initialContact: identifier) { dismiss() }
            }
            .alert("Esqueci minha senha", isPresented: $isForgotPassword) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("A troca de senha por código chega numa próxima versão.")
            }
        }
    }

    private func login() {
        errorMessage = nil
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let session = try auth.login(identifier: identifier, password: password)
                account.adopt(session)
                await backend.silentTestLogin(email: session.email)
                await backend.syncProfile(account.profile)
                dismiss()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}

extension View {
    /// Campo de texto grande, no estilo das telas de entrada.
    func fieldStyle() -> some View {
        font(.inter(.body))
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 50)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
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
