import SwiftUI

/// Abertura do app no primeiro uso, no conceito dos apps de banco modernos:
/// frases grandes em maiúsculas sobre fundo escuro com gradiente, barrinhas de progresso no topo
/// (passam sozinhas) e, embaixo, "Entrar" e "Criar conta" lado a lado.
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var destination: Destination?

    private enum Destination: Identifiable {
        case login, signUp
        var id: Self { self }
    }

    private struct Slide {
        let title: String
        let subtitle: String
        let symbol: String
    }

    private let slides = [
        Slide(title: "Material de obra na sua porta em minutos", subtitle: "Do parafuso à tinta, sem sair da obra.", symbol: "bolt.car.fill"),
        Slide(title: "Acompanhe a entrega ao vivo", subtitle: "Você sabe a hora que chega e quem vai entregar.", symbol: "clock.badge.checkmark.fill"),
        Slide(title: "Pague na entrega", subtitle: "Pix, cartão ou dinheiro, direto com o entregador.", symbol: "qrcode"),
    ]

    var body: some View {
        ZStack {
            background

            VStack(alignment: .leading, spacing: Spacing.lg) {
                progressBars
                HStack {
                    Text("Zé Reboco")
                        .font(.brand(.headline, .extraBold))
                    Spacer()
                    Button("Agora não") { dismiss() }
                        .font(.inter(.subheadline, .semibold))
                }
                .foregroundStyle(.white)

                Text(slides[page].title.uppercased())
                    .font(.brand(.largeTitle, .extraBold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.7)
                    .id(page)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                Text(slides[page].subtitle)
                    .font(.inter(.body, .medium))
                    .foregroundStyle(.white.opacity(0.8))

                Spacer()

                HStack {
                    Spacer()
                    Circle()
                        .fill(.white.opacity(0.08))
                        .frame(width: 220, height: 220)
                        .overlay {
                            PhIcon(slides[page].symbol, size: 110)
                                .foregroundStyle(Color.brand)
                        }
                        .id("icon\(page)")
                        .transition(.scale.combined(with: .opacity))
                    Spacer()
                }

                Spacer()

                HStack(spacing: Spacing.sm) {
                    Button { destination = .login } label: {
                        Text("Entrar")
                            .font(.inter(.body, .semibold))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(.white)
                            .background(.white.opacity(0.14), in: Capsule())
                    }
                    Button { destination = .signUp } label: {
                        Text("Criar conta")
                            .font(.inter(.body, .semibold))
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(.black)
                            .background(.white, in: Capsule())
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(Spacing.md)
        }
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .onTapGesture { advance() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                advance()
            }
        }
        .fullScreenCover(item: $destination) { destination in
            WelcomeView(startWithSignUp: destination == .signUp)
                .onDisappear { dismissIfSignedIn() }
        }
    }

    @Environment(AuthStore.self) private var auth

    private func dismissIfSignedIn() {
        if auth.isSignedIn { dismiss() }
    }

    private func advance() {
        withAnimation(.easeInOut(duration: 0.35)) { page = (page + 1) % slides.count }
    }

    private var background: some View {
        ZStack {
            Color.black
            RadialGradient(colors: [Color.brand.opacity(0.55), .clear], center: .bottomTrailing, startRadius: 20, endRadius: 520)
            RadialGradient(colors: [Color.brandDeep.opacity(0.35), .clear], center: .topLeading, startRadius: 10, endRadius: 380)
        }
        .ignoresSafeArea()
    }

    private var progressBars: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(slides.indices, id: \.self) { index in
                Capsule()
                    .fill(.white.opacity(index <= page ? 0.9 : 0.25))
                    .frame(height: 3)
            }
        }
        .accessibilityHidden(true)
    }
}
