import SwiftUI
import UIKit
import CoreText

/// Tipografia do Zé Reboco (veja docs/DESIGN.md).
///
/// - `Font.brand`: Bricolage Grotesque, para a marca e destaques (títulos, nome do produto, seções).
/// - `Font.inter`: Inter, para o texto normal (nome do item no card, preços, listas, formulários).
///
/// As duas usam `relativeTo:` e por isso acompanham o Dynamic Type do iPhone.
/// Os arquivos ficam em ZeReboco/Fonts (instâncias estáticas das fontes variáveis do
/// Google Fonts, licença OFL) e são registrados em tempo de execução por `AppFonts.register()`.
enum AppFonts {
    enum Brand: String {
        case semibold = "BricolageGrotesque-SemiBold"
        case bold = "BricolageGrotesque-Bold"
        case extraBold = "BricolageGrotesque-ExtraBold"
    }

    enum Text: String {
        case regular = "Inter-Regular"
        case medium = "Inter-Medium"
        case semibold = "Inter-SemiBold"
        case bold = "Inter-Bold"
    }

    /// Registra as fontes do pacote do app. Chamar uma vez, antes da primeira tela.
    static func register() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        configureNavigationBar()
    }

    /// Tamanhos padrão do iOS para cada estilo (tamanho "Large" do Dynamic Type).
    static func size(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline, .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }

    /// Títulos da barra de navegação em Bricolage Grotesque, escalando com o Dynamic Type.
    private static func configureNavigationBar() {
        let appearance = UINavigationBar.appearance()
        if let large = UIFont(name: Brand.extraBold.rawValue, size: 34) {
            appearance.largeTitleTextAttributes = [
                .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large)
            ]
        }
        if let inline = UIFont(name: Brand.bold.rawValue, size: 17) {
            appearance.titleTextAttributes = [
                .font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: inline)
            ]
        }
    }
}

extension Font {
    /// Fonte de marca/destaque (Bricolage Grotesque).
    static func brand(_ style: TextStyle = .title3, _ weight: AppFonts.Brand = .bold) -> Font {
        .custom(weight.rawValue, size: AppFonts.size(for: style), relativeTo: style)
    }

    /// Fonte de texto normal (Inter).
    static func inter(_ style: TextStyle = .body, _ weight: AppFonts.Text = .regular) -> Font {
        .custom(weight.rawValue, size: AppFonts.size(for: style), relativeTo: style)
    }
}
