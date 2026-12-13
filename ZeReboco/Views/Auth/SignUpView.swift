import SwiftUI

/// Cadastro no conceito do iFood: só o essencial, uma pergunta por tela.
/// 1. E-mail ou celular → 2. código de confirmação → 3. nome e sobrenome → 4. o outro contato e a senha.
/// Com servidor: o código vai sempre para o e-mail (SMS custa dinheiro). Quem começa pelo celular
/// informa o e-mail antes do código. No fim, a senha é guardada no servidor.
/// O endereço vem depois, na tela "Onde vamos entregar?".
struct SignUpView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account

    let initialContact: String
    /// Vindo do "Continuar com": o contato já foi digitado e não tem conta, então pula a 1ª etapa.
    var skipContactStep = false
    /// Chamado quando a conta é criada, para fechar o fluxo todo.
    let onFinish: () -> Void

    private enum Step { case contact, email, code, name, finish }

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
            if skipContactStep, step == .contact, contact == nil, Contact(contactText) != nil { next() }
        }
    }

    // MARK: Textos de cada etapa

    private var title: String {
        switch step {
        case .contact: "Qual é o seu e-mail ou celular?"
        case .email: "E o seu e-mail?"
        case .code: "Digite o código"
        case .name: "Como você se chama?"
        case .finish: "Falta pouco"
        }
    }

    private var subtitle: String {
        switch step {
        case .contact: "É com ele que você vai entrar no app."
        case .email: "Mandamos o código de confirmação para o e-mail. Ele também recebe recibos e avisos."
        case .code: "Enviamos um código de \(codeLength) números para \(codeDestination)."
        case .name: "Seu nome aparece para a loja e para o entregador."
        case .finish: contact?.isEmail == true
            ? "Informe seu celular com DDD (para o entregador falar com você) e crie uma senha."
            : "Informe seu e-mail (para recibos e avisos) e crie uma senha."
        }
    }

    /// Para onde foi o código: o e-mail informado (celular com servidor) ou o próprio contato.
    private var codeDestination: String {
        if case .phone = contact, usesServerCode, let email = Contact(otherContact), email.isEmail {
            return email.serverIdentifier
        }
        return contactDescription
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
        case .email:
            TextField("E-mail", text: $otherContact)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isFocused)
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
        case .email: Contact(otherContact)?.isEmail == true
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
            if case .phone = parsed, backend.isOnline {
                step = .email
                isFocused = true
            } else {
                sendCode()
            }
        case .email:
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
        case .email: step = .contact
        case .code: step = { if case .phone = contact, backend.isOnline { return Step.email } else { return Step.contact } }()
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
            if let email = verificationEmail, backend.isOnline,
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
        if usesServerCode, let email = verificationEmail {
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

    /// E-mail que recebe o código: o contato (se for e-mail) ou o e-mail pedido a quem começou pelo celular.
    private var verificationEmail: String? {
        switch contact {
        case .email(let email): email
        case .phone: Contact(otherContact).flatMap { $0.isEmail ? $0.serverIdentifier : nil }
        case nil: nil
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
                let session: AuthStore.Session
                if usesServerCode && backend.isLoggedIn {
                    // Conta no servidor: o código já abriu a sessão; agora grava senha, nome e celular.
                    try await backend.setPassword(password, name: name, phone: phone.isEmpty ? nil : phone)
                    session = auth.adoptServer(name: name, email: email, phone: phone)
                } else {
                    session = try auth.register(name: name, email: email, phone: phone, password: password)
                    await backend.silentTestLogin(email: session.email)
                }
                account.adopt(session)
                await backend.syncProfile(account.profile)
                onFinish()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}
