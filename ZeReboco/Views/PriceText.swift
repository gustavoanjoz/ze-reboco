import SwiftUI

/// Preço com destaque no número inteiro, como os saldos dos apps de banco:
/// "R$" bem menor (não é o importante), "18" grande e ",90" um pouco menor.
struct PriceText: View {
    let cents: Int
    var style: Font.TextStyle = .body
    var weight: AppFonts.Text = .semibold

    private var parts: (currency: String, main: String, decimals: String) {
        let text = Money.format(cents: cents)
        let firstDigit = text.firstIndex(where: \.isNumber) ?? text.startIndex
        let currency = text[..<firstDigit].trimmingCharacters(in: .whitespaces.union(.init(charactersIn: "\u{00A0}")))
        let number = text[firstDigit...]
        guard let comma = number.lastIndex(of: ",") else { return (currency, String(number), "") }
        return (currency, String(number[..<comma]), String(number[comma...]))
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if !parts.currency.isEmpty {
                Text(parts.currency + " ")
                    .font(.inter(Self.smaller(Self.smaller(style)), .medium))
                    .foregroundStyle(.secondary)
            }
            Text(parts.main).font(.inter(style, weight))
            Text(parts.decimals).font(.inter(Self.smaller(style), weight))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Money.format(cents: cents))
    }

    private static func smaller(_ style: Font.TextStyle) -> Font.TextStyle {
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
