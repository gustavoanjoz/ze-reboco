import SwiftUI
import UIKit

/// Ícone de categoria: a ilustração 3D do catálogo de assets (`categoria-<id>`)
/// sobre um quadrado laranja claro. Sem o asset, cai para o SF Symbol da categoria.
///
/// Os ícones atuais são provisórios (Microsoft Fluent Emoji 3D, licença MIT,
/// ver docs/licencas). Para trocar pelos definitivos basta substituir os PNGs
/// mantendo os mesmos nomes: nenhum código muda.
struct CategoryIcon: View {
    let category: Category
    var size: CGFloat = 60

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
    }

    var body: some View {
        Group {
            if UIImage(named: category.imageName) != nil {
                shape
                    .fill(Color.brand.opacity(0.10))
                    .frame(width: size, height: size)
                    .overlay {
                        Image(category.imageName)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .padding(size * 0.14)
                    }
            } else {
                ProductThumbnail(symbol: category.symbol, size: size)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        ForEach(SampleData.categories.prefix(4)) { CategoryIcon(category: $0) }
    }
    .padding()
}
