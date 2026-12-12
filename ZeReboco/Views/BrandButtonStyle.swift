import SwiftUI

/// Componentes da marca com Liquid Glass (iOS 26). Em versões anteriores do iOS,
/// cai para o visual equivalente do iOS 18. Veja docs/DESIGN.md.
extension View {
    /// Botão principal: vidro proeminente laranja no iOS 26, `.borderedProminent` antes.
    /// Texto em negrito porque branco sobre #FF4500 (3,4:1) só passa como texto grande/negrito.
    @ViewBuilder
    func brandProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            font(.inter(.headline, .semibold))
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .tint(.brand)
        } else {
            font(.inter(.headline, .semibold))
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.brand)
        }
    }

    /// Fundo de barras fixas no rodapé. No iOS 26 não há fundo: o botão de vidro flutua sobre o conteúdo.
    @ViewBuilder
    func bottomBarBackground() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            background(.bar)
        }
    }

    /// Cápsula de vidro interativo (seletor de quantidade).
    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: .capsule)
        } else {
            background(Color(.secondarySystemFill), in: Capsule())
        }
    }

    /// Cartão de destaque: vidro tingido com o laranja escuro (texto branco legível) no iOS 26.
    @ViewBuilder
    func brandGlassCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(.brandDeep), in: shape)
        } else {
            background(Color.brandDeep, in: shape)
        }
    }

    /// No iOS 26, a barra de abas encolhe ao rolar para baixo.
    @ViewBuilder
    func minimizeTabBarOnScroll() -> some View {
        if #available(iOS 26.0, *) {
            tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}
