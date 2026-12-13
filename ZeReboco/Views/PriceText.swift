import SwiftUI

/// Preço com os centavos menores, como os saldos dos apps de banco: "R$ 18" grande e ",90" menor.
struct PriceText: View {
    let cents: Int
    var style: Font.TextStyle = .body
    var weight: AppFonts.Text = .semibold

    private var parts: (main: String, decimals: String) {
        let text = Money.format(cents: cents)
        guard let comma = text.lastIndex(of: ",") else { return (text, "") }
        return (String(text[..<comma]), String(text[comma...]))
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(parts.main).font(.inter(style, weight))
            Text(parts.decimals).font(.inter(smallerStyle, weight))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Money.format(cents: cents))
    }

    private var smallerStyle: Font.TextStyle {
        switch style {
        case .largeTitle: .title2
        case .title: .title3
        case .title2: .headline
        case .title3, .headline, .body: .subheadline
        case .callout, .subheadline: .footnote
        default: .caption2
        }
    }
}
