import SwiftUI

/// Tokens de design do Zé Reboco. Veja docs/DESIGN.md.
///
/// Cores (geradas pelo Xcode a partir do Assets.xcassets):
/// - `Color.brand` (#FF4500): ícones, tint de controles e botões com texto em negrito.
///   Branco sobre ele dá 3,4:1, então só serve para texto grande ou em negrito.
/// - `Color.brandText` (#C73600 claro / #FF6A33 escuro): texto laranja sobre fundo do sistema (≥ 4,5:1).
/// - `Color.brandDeep` (#C73600): fundo de faixas com texto branco comum (5,3:1).
enum Spacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

enum Radius {
    static let card: CGFloat = 20
    static let field: CGFloat = 12
}

// MARK: - Cores por papel (regra 60-30-10, veja docs/DESIGN.md)
//
// 60%: fundo neutro (`canvas`), 30%: superfícies e texto (`surface`, primary/secondary),
// 10%: laranja da marca só como acento (botão principal, seleção, um ícone de destaque).
// Estados: verde = sucesso, vermelho = erro. Tudo se adapta ao modo escuro.
extension Color {
    /// Fundo das telas (60%).
    static let canvas = Color(.systemGroupedBackground)
    /// Cartões e linhas sobre o fundo (30%).
    static let surface = Color(.secondarySystemGroupedBackground)
    /// Sucesso: entregue, confirmado, frete grátis.
    static let success = Color(.systemGreen)
    /// Erro e ações destrutivas.
    static let danger = Color(.systemRed)
}

/// Fundo com gradiente sutil: um brilho laranja bem leve no topo que some no fundo neutro.
/// Usado em poucas telas (Início, entrada, cadastro), para não pesar.
struct AppBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .top) {
            Color.canvas
            LinearGradient(
                colors: [Color.brand.opacity(colorScheme == .dark ? 0.22 : 0.14), Color.brand.opacity(0)],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 360)
            RadialGradient(
                colors: [Color.orange.opacity(colorScheme == .dark ? 0.12 : 0.10), .clear],
                center: .topTrailing, startRadius: 10, endRadius: 320
            )
            .frame(height: 360)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Cartão neutro com cantos bem arredondados.
    func card(padding: CGFloat = Spacing.md) -> some View {
        self.padding(padding)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    /// Fundo com gradiente sutil (também esconde o fundo padrão de List e Form).
    func appBackground() -> some View {
        scrollContentBackground(.hidden)
            .background { AppBackground() }
    }
}

/// Aparência escolhida no perfil: segue o iPhone, sempre claro ou sempre escuro.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Automático"
        case .light: "Claro"
        case .dark: "Escuro"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
