import SwiftUI

/// Foto do produto (carregada por URL) sobre fundo branco, ou um SF Symbol
/// sobre fundo laranja claro quando não há foto ou ela não carrega.
struct ProductThumbnail: View {
    let symbol: String
    var imageURL: URL? = nil
    var size: CGFloat = 56

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
    }

    var body: some View {
        Group {
            if let imageURL {
                AsyncImage(url: imageURL, transaction: Transaction(animation: .default)) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .padding(size * 0.06)
                            .frame(width: size, height: size)
                            .background(Color.white, in: shape)
                    case .failure:
                        symbolTile
                    default:
                        shape.fill(Color(.secondarySystemFill))
                            .frame(width: size, height: size)
                            .overlay { ProgressView() }
                    }
                }
            } else {
                symbolTile
            }
        }
        .clipShape(shape)
        // Borda cinza bem fina: no modo claro, a foto de fundo branco não se mistura com o fundo.
        .overlay { shape.strokeBorder(Color(.separator), lineWidth: 0.5) }
        .accessibilityHidden(true)
    }

    private var symbolTile: some View {
        shape
            .fill(Color(.tertiarySystemFill))
            .frame(width: size, height: size)
            .overlay {
                PhIcon(symbol, size: size * 0.42)
                    .foregroundStyle(.secondary)
            }
    }
}

#Preview {
    VStack {
        ProductThumbnail(symbol: "hammer.fill", size: 120)
        ProductThumbnail(symbol: "hammer.fill", imageURL: SampleData.products[0].imageURL, size: 120)
    }
}
