import SwiftUI

/// Cadastro no conceito do iFood: só o essencial, uma pergunta por tela.
/// 1. E-mail ou celular → 2. código de confirmação → 3. nome e sobrenome → 4. o outro contato e a senha.
/// O endereço vem depois, na tela "Onde vamos entregar?".
struct SignUpView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account

    let initialContact: String
    /// Chamado quando a conta é criada, para fechar o fluxo todo.
    let onFinish: () -> Void

    private enum Step { case contact, code, name, finish }

    @State private var step: Step = .contact
    @State private var contactText = ""
    @State private var contact: Contact?
    @State private var expectedCode = ""
    @State private var codeLength = 6
    @State private var usesServerCode = false
    @State private var code = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var otherContact = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isWorking = false
    @FocusState private var isFocused: Bool

    var body: some View {
        BottomAnchoredScroll {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text(title)
                    .font(.brand(.title, .extraBold))
                Text(subtitle)
                    .font(.inter(.body))
                    .foregroundStyle(.secondary)

                fields

                if let errorMessage {
                    Label(errorMessage, ph: "exclamationmark.circle")
                        .font(.inter(.subheadline))
                        .foregroundStyle(Color.danger)
                }

                Button(action: next) {
                    Group {
                        if isWorking { ProgressView() } else { Text(step == .finish ? "Criar conta" : "Continuar") }
                    }
                    .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .disabled(isWorking || !canContinue)

                if step == .finish {
                    Text("Ao criar a conta, você concorda com os termos de uso e a política de privacidade do Zé Reboco.")
                        .font(.inter(.footnote))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(Spacing.md)
        }
        .background(Color.canvas)
        .navigationTitle("Criar conta")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if step != .contact {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Voltar") { back() }
                }
            }
        }
        .navigationBarBackButtonHidden(step != .contact)
        .onAppear {
            if contactText.isEmpty { contactText = initialContact }
            isFocused = true
        }
    }

    // MARK: Textos de cada etapa

    private var title: String {
        switch step {
        case .contact: "Qual é o seu e-mail ou celular?"
        case .code: "Digite o código"
        case .name: "Como você se chama?"
        case .finish: "Falta pouco"
        }
    }

    private var subtitle: String {
        switch step {
        case .contact: "É com ele que você vai entrar no app."
        case .code: "Enviamos um código de \(codeLength) números para \(contactDescription)."
        case .name: "Seu nome aparece para a loja e para o entregador."
        case .finish: contact?.isEmail == true
            ? "Informe seu celular com DDD (para o entregador falar com você) e crie uma senha."
            : "Informe seu e-mail (para recibos e avisos) e crie uma senha."
        }
    }

    private var contactDescription: String {
        switch contact {
        case .email(let email): email
        case .phone(let phone): Contact.formatPhone(phone)
        case nil: ""
        }
    }

    @ViewBuilder private var fields: some View {
        switch step {
        case .contact:
            TextField("E-mail ou celular com DDD", text: $contactText)
                .keyboardType(.emailAddress)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isFocused)
                .mask(.emailOrPhone, $contactText)
                .fieldStyle()
        case .code:
            OTPField(code: $code, length: codeLength) { _ in verifyCode() }
            // Sem e-mail/SMS de verdade ainda: o código aparece aqui (modo de teste).
            HStack {
                Text(usesServerCode ? "Servidor de teste: código \(expectedCode)." : "Modo de teste: código \(expectedCode).")
                    .font(.inter(.footnote))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Usar código") { code = expectedCode }
                    .font(.inter(.footnote, .semibold))
                    .foregroundStyle(Color.brandText)
            }
            Button("Reenviar código") { sendCode() }
                .font(.inter(.subheadline, .semibold))
                .foregroundStyle(Color.brandText)
        case .name:
            TextField("Nome", text: $firstName)
                .textContentType(.givenName)
                .focused($isFocused)
                .fieldStyle()
            TextField("Sobrenome", text: $lastName)
                .textContentType(.familyName)
                .fieldStyle()
        case .finish:
            if contact?.isEmail == true {
                TextField("Celular com DDD", text: $otherContact)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .focused($isFocused)
                    .mask(.phone, $otherContact)
                    .fieldStyle()
            } else {
                TextField("E-mail", text: $otherContact)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .fieldStyle()
            }
            SecureField("Senha (mínimo 6 caracteres)", text: $password)
                .textContentType(.newPassword)
                .fieldStyle()
        }
    }

    private var canContinue: Bool {
        switch step {
        case .contact: Contact(contactText) != nil
        case .code: code.filter(\.isNumber).count == codeLength
        case .name: !firstName.trimmingCharacters(in: .whitespaces).isEmpty
            && !lastName.trimmingCharacters(in: .whitespaces).isEmpty
        case .finish:
            switch Contact(otherContact) {
            case .phone: contact?.isEmail == true && password.count >= 6
            case .email: contact?.isEmail == false && password.count >= 6
            case nil: false
            }
        }
    }

    // MARK: Ações

    private func next() {
        errorMessage = nil
        switch step {
        case .contact:
            guard let parsed = Contact(contactText) else { return }
            if auth.accountExists(for: contactText) {
                errorMessage = AuthStore.AuthError.accountExists.errorDescription
                return
            }
            contact = parsed
            sendCode()
        case .code:
            verifyCode()
        case .name:
            step = .finish
            isFocused = true
        case .finish:
            createAccount()
        }
    }

    private func back() {
        errorMessage = nil
        switch step {
        case .contact: break
        case .code: step = .contact
        case .name: step = .code
        case .finish: step = .name
        }
    }

    /// E-mail com servidor em modo de teste: código real da API (dev_code). Senão, código local de teste.
    private func sendCode() {
        isWorking = true
        Task {
            defer { isWorking = false }
            code = ""
            if case .email(let email) = contact, backend.isOnline,
               let serverCode = try? await backend.startLogin(email: email) {
                expectedCode = serverCode
                usesServerCode = true
            } else {
                expectedCode = String(format: "%06d", Int.random(in: 0...999_999))
                usesServerCode = false
            }
            codeLength = expectedCode.count
            step = .code
            isFocused = true
        }
    }

    private func verifyCode() {
        guard step == .code, !isWorking else { return }
        let typed = code.filter(\.isNumber)
        if usesServerCode, case .email(let email) = contact {
            isWorking = true
            Task {
                defer { isWorking = false }
                do {
                    try await backend.verify(email: email, code: typed)
                    step = .name
                    isFocused = true
                } catch {
                    errorMessage = (error as? LocalizedError)?.errorDescription
                    code = ""
                }
            }
        } else if typed == expectedCode {
            step = .name
            isFocused = true
        } else {
            errorMessage = "Código incorreto."
            code = ""
        }
    }

    private func createAccount() {
        guard let contact, let other = Contact(otherContact) else { return }
        var email = "", phone = ""
        switch contact {
        case .email(let e): email = e
        case .phone(let p): phone = p
        }
        switch other {
        case .email(let e): if email.isEmpty { email = e }
        case .phone(let p): if phone.isEmpty { phone = p }
        }
        let name = "\(firstName.trimmingCharacters(in: .whitespaces)) \(lastName.trimmingCharacters(in: .whitespaces))"
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let session = try auth.register(name: name, email: email, phone: phone, password: password)
                account.adopt(session)
                await backend.silentTestLogin(email: session.email)
                await backend.syncProfile(account.profile)
                onFinish()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}
