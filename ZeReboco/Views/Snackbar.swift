import SwiftUI
import Observation

/// Avisos curtos na parte de baixo da tela (snack bar): "Adicionado ao carrinho", "Endereço salvo"...
/// Qualquer tela chama `snackbar.show(...)`; o RootView desenha o aviso por cima das abas.
@Observable
@MainActor
final class SnackbarCenter {
    struct Message: Identifiable, Equatable {
        enum Tone { case info, success, error }
        let id = UUID()
        let text: String
        var tone: Tone = .info
        var actionTitle: String? = nil
        var action: (() -> Void)? = nil

        static func == (a: Message, b: Message) -> Bool { a.id == b.id }
    }

    private(set) var current: Message?
    private var hideTask: Task<Void, Never>?

    func show(_ text: String, tone: Message.Tone = .info, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        current = Message(text: text, tone: tone, actionTitle: actionTitle, action: action)
        UIAccessibility.post(notification: .announcement, argument: text)
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(actionTitle == nil ? 2.5 : 4))
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    func dismiss() {
        hideTask?.cancel()
        current = nil
    }
}

/// Desenho do aviso: cápsula escura (como no iOS), ícone na cor do tom e ação opcional.
struct SnackbarView: View {
    let message: SnackbarCenter.Message
    let onDismiss: () -> Void

    private var symbol: String {
        switch message.tone {
        case .info: "bell.badge.fill"
        case .success: "checkmark.circle.fill"
        case .error: "exclamationmark.triangle.fill"
        }
    }

    private var tone: Color {
        switch message.tone {
        case .info: .white
        case .success: Color(red: 0.30, green: 0.85, blue: 0.45)
        case .error: Color(red: 1.0, green: 0.45, blue: 0.42)
        }
    }

    var body: some View {
        HStack(spacing: Spacing.sm) {
            PhIcon(symbol, size: 20).foregroundStyle(tone)
            Text(message.text)
                .font(.inter(.subheadline, .medium))
                .foregroundStyle(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let title = message.actionTitle {
                Button(title) {
                    message.action?()
                    onDismiss()
                }
                .font(.inter(.subheadline, .bold))
                .foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.27))
            }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 52)
        .background(Color(white: 0.13), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        .padding(.horizontal, Spacing.md)
        .onTapGesture(perform: onDismiss)
        .gesture(DragGesture(minimumDistance: 10).onEnded { if $0.translation.height > 0 { onDismiss() } })
    }
}

extension View {
    /// Mostra o aviso atual da `SnackbarCenter` acima da barra de abas.
    /// `raised`: sobe o snackbar para não cobrir o aviso de "sem internet".
    func snackbarHost(_ center: SnackbarCenter, raised: Bool = false) -> some View {
        overlay(alignment: .bottom) {
            if let message = center.current {
                SnackbarView(message: message) { center.dismiss() }
                    .padding(.bottom, raised ? 144 : 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(message.id)
            }
        }
        .animation(.snappy, value: center.current)
    }
}

/// Recarregar o catálogo (puxar para atualizar). O RootView define; telas chamam com `await reloadCatalog()`.
private struct ReloadCatalogKey: EnvironmentKey {
    static let defaultValue: () async -> Void = {}
}

extension EnvironmentValues {
    var reloadCatalog: () async -> Void {
        get { self[ReloadCatalogKey.self] }
        set { self[ReloadCatalogKey.self] = newValue }
    }
}
