import SwiftUI

/// Foto da loja. Regra (docs/DESIGN.md): toda loja aparece sempre com imagem.
/// - Com foto/logo da API: a foto, recortada em círculo (cache e tamanho certo pelo ImagePipeline).
/// - Sem foto (ou enquanto carrega / se falhar): um logo desenhado com a cor da loja em degradê e as
///   iniciais na fonte da marca. Sem cor na API, a cor sai do nome (sempre a mesma para a mesma loja),
///   então nenhuma loja fica com círculo cinza.
struct StoreAvatar: View {
    let name: String
    /// Cor da loja ("#RRGGBB").
    var colorHex: String? = nil
    var imageURL: URL? = nil
    var size: CGFloat = 32

    init(name: String, colorHex: String? = nil, imageURL: URL? = nil, size: CGFloat = 32) {
        self.name = name
        self.colorHex = colorHex
        self.imageURL = imageURL
        self.size = size
    }

    init(store: StoreInfo, size: CGFloat = 32) {
        self.init(name: store.name, colorHex: store.brandColorHex, imageURL: store.logoURL, size: size)
    }

    var body: some View {
        Group {
            if let imageURL {
                RemoteImage(url: imageURL, points: size) { image in
                    image.scaledToFill()
                } placeholder: {
                    drawnLogo
                } failure: {
                    drawnLogo
                }
            } else {
                drawnLogo
            }
        }
        .frame(width: size, height: size)
        .background(Color.white)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(Color(.separator), lineWidth: 0.5) }
        .accessibilityHidden(true)
    }

    // MARK: Logo desenhado

    private var initials: String {
        let skip: Set<String> = ["de", "da", "do", "das", "dos", "e", "&"]
        let words = name.split(separator: " ").filter { !skip.contains($0.lowercased()) }
        return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    /// Cores sóbrias (sem o laranja da marca, que é só acento), escolhidas pelo nome.
    private static let palette: [String] = [
        "#2F6B4F", "#1F5F8B", "#6B4FA0", "#9A3B3B", "#3D5A80", "#7A5C2E", "#2E7D7A", "#5B6770",
    ]

    private var baseColor: Color {
        if let colorHex, let color = Color(hex: colorHex) { return color }
        // Hash estável (o hashValue do Swift muda a cada abertura do app).
        let sum = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFF_FFFF }
        return Color(hex: Self.palette[sum % Self.palette.count]) ?? .gray
    }

    private var drawnLogo: some View {
        ZStack {
            Circle().fill(baseColor.gradient)
            // Brilho suave no alto, como num ícone.
            Circle()
                .fill(LinearGradient(colors: [.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center))
            if size >= 44 {
                VStack(spacing: size * 0.02) {
                    PhIcon("storefront", size: size * 0.3)
                    Text(initials)
                        .font(.custom(AppFonts.Brand.extraBold.rawValue, fixedSize: size * 0.24))
                }
                .foregroundStyle(.white)
            } else {
                Text(initials)
                    .font(.custom(AppFonts.Brand.extraBold.rawValue, fixedSize: size * 0.42))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
            }
        }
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
    HStack {
        StoreAvatar(name: "Center Okinalar Kodama", size: 72)
        StoreAvatar(name: "Casa do Construtor", size: 44)
        StoreAvatar(name: "Depósito Silva", size: 18)
    }
}
