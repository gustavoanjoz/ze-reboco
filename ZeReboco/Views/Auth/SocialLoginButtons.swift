import SwiftUI

/// "Continuar com Apple" e "Continuar com Google".
/// Apple ainda só guarda o lugar: exige a conta paga de desenvolvedor (US$ 99/ano).
/// Google entra de verdade quando o app tem o id do cliente (GoogleConfig) e a tela passa `onGoogle`.
struct SocialLoginButtons: View {
    var isWorking = false
    var onGoogle: (() -> Void)?
    @State private var comingSoon: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Button {
                comingSoon = "Apple"
            } label: {
                // Como o botão oficial da Apple: preto com texto branco no claro, branco com texto preto no escuro.
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "apple.logo")
                    Text("Continuar com Apple")
                }
                .font(.system(.body, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                .background(colorScheme == .dark ? Color.white : Color.black, in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                if let onGoogle, GoogleConfig.isConfigured {
                    onGoogle()
                } else {
                    comingSoon = "Google"
                }
            } label: {
                HStack(spacing: Spacing.sm) {
                    if isWorking {
                        ProgressView().tint(.gray)
                    } else {
                        GoogleMark()
                    }
                    Text("Continuar com Google")
                }
                // Padrão do Google: fundo branco, borda cinza, texto escuro (#1F1F1F) e o "G" de 4 cores.
                .font(.system(.body, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(Color(red: 0.12, green: 0.12, blue: 0.12))
                .background(Color.white, in: Capsule())
                .overlay { Capsule().strokeBorder(Color(red: 0.45, green: 0.47, blue: 0.46), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .disabled(isWorking)
        }
        .alert("Em breve", isPresented: Binding(get: { comingSoon != nil }, set: { if !$0 { comingSoon = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("O login com \(comingSoon ?? "") chega numa próxima versão. Por enquanto, entre com e-mail ou celular e senha.")
        }
    }
}

/// "G" oficial do Google, nas 4 cores (asset vetorial google-g, renderizado no original).
private struct GoogleMark: View {
    var body: some View {
        Image("google-g")
            .resizable()
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}
