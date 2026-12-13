import SwiftUI

/// Avatar da loja. Enquanto as lojas não têm foto, é um círculo neutro com as iniciais.
struct StoreAvatar: View {
    let name: String
    /// Cor da loja ("#RRGGBB"). Sem cor, o círculo é neutro.
    var colorHex: String? = nil
    var size: CGFloat = 32

    private var initials: String {
        let skip: Set<String> = ["de", "da", "do", "das", "dos", "e"]
        let words = name.split(separator: " ").filter { !skip.contains($0.lowercased()) }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    var body: some View {
        let color = colorHex.flatMap(Color.init(hex:))
        Circle()
            .fill(color ?? Color(.tertiarySystemFill))
            .frame(width: size, height: size)
            .overlay {
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(color == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.white))
                    .minimumScaleFactor(0.5)
            }
            .overlay { Circle().strokeBorder(Color(.separator), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

extension Color {
    /// "#RRGGBB" → Color. nil se o texto não for uma cor válida.
    init?(hex: String) {
        let digits = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}

#Preview {
    StoreAvatar(name: "Center Okinalar Kodama", size: 48)
}
