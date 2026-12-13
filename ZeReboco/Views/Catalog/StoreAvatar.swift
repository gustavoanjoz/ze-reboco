import SwiftUI

/// Avatar da loja. Enquanto as lojas não têm foto, é um círculo neutro com as iniciais.
struct StoreAvatar: View {
    let name: String
    var size: CGFloat = 32

    private var initials: String {
        let skip: Set<String> = ["de", "da", "do", "das", "dos", "e"]
        let words = name.split(separator: " ").filter { !skip.contains($0.lowercased()) }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    var body: some View {
        Circle()
            .fill(Color(.tertiarySystemFill))
            .frame(width: size, height: size)
            .overlay {
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(.secondary)
                    .minimumScaleFactor(0.5)
            }
            .overlay { Circle().strokeBorder(Color(.separator), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

#Preview {
    StoreAvatar(name: "Center Okinalar Kodama", size: 48)
}
