import SwiftUI

/// Tela de falha com "Tentar de novo". Escolhe ícone e texto pelo tipo de erro:
/// sem internet, internet lenta ou servidor com problema.
struct ErrorStateView: View {
    let error: Error?
    var title: String? = nil
    let retry: () async -> Void
    @State private var isRetrying = false

    private var apiError: APIError? { error as? APIError }

    private var icon: String {
        switch apiError {
        case .offline: "wifi.slash"
        case .slow: "tortoise.fill"
        default: "exclamationmark.triangle"
        }
    }

    private var heading: String {
        if let title { return title }
        switch apiError {
        case .offline: return "Sem internet"
        case .slow: return "Internet lenta"
        default: return "Algo deu errado"
        }
    }

    private var message: String {
        (error as? LocalizedError)?.errorDescription ?? "Tente de novo em instantes."
    }

    var body: some View {
        ContentUnavailableView {
            Label(heading, ph: icon)
        } description: {
            Text(message)
        } actions: {
            Button {
                isRetrying = true
                Task {
                    await retry()
                    isRetrying = false
                }
            } label: {
                if isRetrying {
                    ProgressView().frame(minWidth: 120)
                } else {
                    Text("Tentar de novo").frame(minWidth: 120)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isRetrying)
        }
    }
}

/// Aviso fixo de "sem internet", acima da barra de abas. Some sozinho quando a conexão volta.
struct OfflineBanner: View {
    var body: some View {
        Label("Sem internet. Mostrando o que já foi carregado.", ph: "wifi.slash")
            .font(.inter(.footnote, .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 36)
            .background(Color(white: 0.15), in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
            .accessibilityAddTraits(.isStaticText)
    }
}

extension View {
    /// Mostra o OfflineBanner enquanto o aparelho estiver sem internet.
    func offlineBanner(_ network: NetworkMonitor) -> some View {
        overlay(alignment: .bottom) {
            if !network.isOnline {
                OfflineBanner()
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: network.isOnline)
    }
}

/// Falha dentro de uma tela que ainda mostra conteúdo (ex.: Início com o catálogo antigo):
/// cartão discreto com o motivo e "Tentar de novo".
struct InlineErrorCard: View {
    let message: String
    let retry: () async -> Void
    @State private var isRetrying = false

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            PhIcon("exclamationmark.triangle", size: 20)
                .foregroundStyle(Color.danger)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(message)
                    .font(.inter(.subheadline))
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    isRetrying = true
                    Task {
                        await retry()
                        isRetrying = false
                    }
                } label: {
                    if isRetrying { ProgressView() } else { Text("Tentar de novo").font(.inter(.subheadline, .semibold)) }
                }
                .buttonStyle(.bordered)
                .disabled(isRetrying)
            }
            Spacer(minLength: 0)
        }
        .card()
    }
}
