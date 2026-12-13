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
    @State private var isSigningUp: Bool
    @State private var isForgotPassword = false
    @FocusState private var focused: Field?

    private enum Field { case identifier, password }

    /// `startWithSignUp`: abre direto no cadastro (botão "Criar conta" da abertura).
    init(startWithSignUp: Bool = false) {
        _isSigningUp = State(initialValue: startWithSignUp)
    }

    var body: some View {
        NavigationStack {
            BottomAnchoredScroll {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Que bom ver você")
                            .font(.brand(.largeTitle, .extraBold))
                        Text("Entre com o e-mail ou o celular da sua conta.")
                            .font(.inter(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, Spacing.sm)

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

                    Button("Esqueci minha senha") { isForgotPassword = true }
                        .font(.inter(.subheadline, .semibold))
                        .foregroundStyle(Color.brandText)

                    if let errorMessage {
                        Label(errorMessage, ph: "exclamationmark.circle")
                            .font(.inter(.subheadline))
                            .foregroundStyle(Color.danger)
                    }

                    Button(action: login) {
                        Group {
                            if isWorking { ProgressView() } else { Text("Continuar") }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .brandProminentButton()
                    .disabled(isWorking || identifier.isEmpty || password.isEmpty)

                    HStack {
                        Rectangle().fill(Color(.separator)).frame(height: 1)
                        Text("ou").font(.inter(.footnote)).foregroundStyle(.secondary)
                        Rectangle().fill(Color(.separator)).frame(height: 1)
                    }

                    SocialLoginButtons()

                    HStack(spacing: Spacing.xs) {
                        Text("Não tem conta?").foregroundStyle(.secondary)
                        Button("Criar conta") { isSigningUp = true }
                            .font(.inter(.subheadline, .semibold))
                            .foregroundStyle(Color.brandText)
                    }
                    .font(.inter(.subheadline))
                    .frame(maxWidth: .infinity)

                    Text("Teste: usuário admin, senha 123456.")
                        .font(.inter(.footnote))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
                .padding(Spacing.md)
            }
            .background(Color.canvas)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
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
