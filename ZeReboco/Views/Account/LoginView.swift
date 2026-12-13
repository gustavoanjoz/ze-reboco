import SwiftUI

/// Login por código enviado ao e-mail (POST /v1/auth/email/start e /verify).
struct LoginView: View {
    @Environment(BackendStore.self) private var backend
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var devCode: String?
    @State private var isWorking = false
    @State private var errorMessage: String?
    @FocusState private var focused: Field?

    private enum Field { case email, code }

    private var isValidEmail: Bool {
        let parts = email.split(separator: "@")
        return parts.count == 2 && parts[1].contains(".")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("seu@email.com", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focused, equals: .email)
                        .disabled(codeSent)
                } header: {
                    Text("E-mail")
                } footer: {
                    Text("Vamos mandar um código de 6 números. Sem senha.")
                }

                if codeSent {
                    Section {
                        OTPField(code: $code) { _ in verify() }
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    } header: {
                        Text("Código")
                    } footer: {
                        if let devCode {
                            // Servidor em modo de desenvolvimento: ainda não envia e-mail de verdade.
                            HStack {
                                Text("Servidor de teste: código \(devCode).")
                                Spacer()
                                Button("Usar código") { code = devCode }
                                    .font(.inter(.footnote, .semibold))
                            }
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, ph: "exclamationmark.circle").foregroundStyle(Color.danger)
                    }
                }
            }
            .navigationTitle("Entrar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: codeSent ? verify : sendCode) {
                    Group {
                        if isWorking { ProgressView() } else { Text(codeSent ? "Entrar" : "Enviar código") }
                    }
                    .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .disabled(isWorking || (codeSent ? code.filter(\.isNumber).count != 6 : !isValidEmail))
                .padding(Spacing.md)
                .bottomBarBackground()
            }
            .onAppear {
                if email.isEmpty { email = account.profile.email }
                focused = .email
            }
        }
    }

    private func sendCode() {
        run {
            devCode = try await backend.startLogin(email: email.trimmingCharacters(in: .whitespaces).lowercased())
            codeSent = true
            focused = nil
        }
    }

    private func verify() {
        guard !isWorking else { return }
        run {
            let cleanEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
            try await backend.verify(email: cleanEmail, code: code.filter(\.isNumber))
            if account.profile.email.isEmpty { account.profile.email = cleanEmail }
            await backend.syncProfile(account.profile)
            dismiss()
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        errorMessage = nil
        isWorking = true
        Task {
            defer { isWorking = false }
            do { try await work() } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Tente de novo."
            }
        }
    }
}
