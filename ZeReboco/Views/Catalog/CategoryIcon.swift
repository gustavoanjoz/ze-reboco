import SwiftUI
import UIKit

/// Ícone de categoria: a ilustração 3D do catálogo de assets (`categoria-<id>`)
/// colorida, sobre o quadrado neutro `Color.surface` (o laranja fica só na interface). Sem o asset, cai para o SF Symbol da categoria.
///
/// Os ícones foram gerados no Nano Banana 2 pelo Figma (ver docs/DESIGN.md).
/// Para trocar, basta substituir os PNGs mantendo os mesmos nomes.
struct CategoryIcon: View {
    let category: Category
    var size: CGFloat = 60
    /// Na Início o objeto é maior que o quadrado e "vaza" pela borda de cima.
    /// Em listas (busca) fica contido.
    var overflows = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
    }

    var body: some View {
        Group {
            if UIImage(named: category.imageName) != nil {
                if overflows {
                    shape
                        .fill(Color.surface)
                        .frame(width: size, height: size)
                        .overlay(alignment: .bottom) {
                            // Mesmo tamanho do quadrado, subido 16%: vaza só pelo topo.
                            // A máscara corta qualquer sobra nas laterais e embaixo.
                            artwork
                                .frame(width: size * 0.96, height: size * 0.96)
                                .padding(.bottom, size * 0.2)
                                .frame(width: size, height: size * 1.16, alignment: .bottom)
                                .mask(alignment: .bottom) {
                                    UnevenRoundedRectangle(
                                        bottomLeadingRadius: size * 0.22,
                                        bottomTrailingRadius: size * 0.22,
                                        style: .continuous
                                    )
                                    .frame(width: size, height: size * 1.16)
                                }
                        }
                        .padding(.top, size * 0.16)
                } else {
                    shape
                        .fill(Color.surface)
                        .frame(width: size, height: size)
                        .overlay { artwork.padding(size * 0.14) }
                }
            } else {
                ProductThumbnail(symbol: category.symbol, size: size)
            }
        }
        .accessibilityHidden(true)
    }

    private var artwork: some View {
        Image(category.imageName)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
    }
}

#Preview {
    HStack {
        ForEach(SampleData.categories.prefix(4)) { CategoryIcon(category: $0, overflows: true) }
    }
    .padding()
}
