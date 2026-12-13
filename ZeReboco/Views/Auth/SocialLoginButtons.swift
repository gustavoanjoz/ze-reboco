import SwiftUI

/// "Continuar com Apple" e "Continuar com Google": por enquanto só guardam o lugar.
/// Login com Apple exige a conta paga de desenvolvedor (US$ 99/ano); Google precisa de um
/// projeto no Google Cloud. Os dois entram num lote futuro.
struct SocialLoginButtons: View {
    @State private var comingSoon: String?

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Button {
                comingSoon = "Apple"
            } label: {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "apple.logo")
                    Text("Continuar com Apple")
                }
                .font(.inter(.body, .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(.white)
                .background(.black, in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                comingSoon = "Google"
            } label: {
                HStack(spacing: Spacing.sm) {
                    GoogleMark()
                    Text("Continuar com Google")
                }
                .font(.inter(.body, .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(.primary)
                .background(Color(.systemBackground), in: Capsule())
                .overlay(Capsule().strokeBorder(Color(.separator)))
            }
            .buttonStyle(.plain)
        }
        .alert("Em breve", isPresented: Binding(get: { comingSoon != nil }, set: { if !$0 { comingSoon = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("O login com \(comingSoon ?? "") chega numa próxima versão. Por enquanto, entre com e-mail ou celular e senha.")
        }
    }
}

/// "G" simples nas cores do Google, desenhado no app (sem usar o logo oficial como imagem).
private struct GoogleMark: View {
    var body: some View {
        Text("G")
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .foregroundStyle(
                LinearGradient(colors: [.blue, .red, .yellow, .green], startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .accessibilityHidden(true)
    }
}
