import SwiftUI
import UIKit

/// Rota da casa "Todas" das categorias na Início.
struct AllCategoriesRoute: Hashable {}

extension Category {
    /// Cor do cartão de categoria na Busca (estilo "Navegar por tudo" do Spotify).
    /// Cores escuras e saturadas, para o texto branco ter contraste. Categoria nova cai numa cor pela posição do id.
    var browseColor: Color {
        switch id {
        case "ferramentas": Color(red: 0.73, green: 0.18, blue: 0.18)
        case "eletrica": Color(red: 0.62, green: 0.45, blue: 0.02)
        case "hidraulica": Color(red: 0.10, green: 0.38, blue: 0.75)
        case "tintas": Color(red: 0.49, green: 0.23, blue: 0.72)
        case "ferragens": Color(red: 0.30, green: 0.36, blue: 0.43)
        case "iluminacao": Color(red: 0.80, green: 0.38, blue: 0.05)
        case "casa": Color(red: 0.13, green: 0.50, blue: 0.32)
        case "utilidades": Color(red: 0.05, green: 0.47, blue: 0.52)
        case "jardim": Color(red: 0.33, green: 0.47, blue: 0.10)
        default:
            [Color.indigo, .teal, .pink, .brown][id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 4]
        }
    }
}

/// Cartão de categoria da Busca: cor chapada, ícone 3D grande e centralizado e o nome
/// centralizado embaixo (de propósito diferente do Spotify, que põe o nome à esquerda e o ícone girado no canto).
struct CategoryBrowseCard: View {
    let category: Category

    var body: some View {
        VStack(spacing: Spacing.xs) {
            Group {
                if UIImage(named: category.imageName) != nil {
                    Image(category.imageName).resizable().scaledToFit()
                } else {
                    PhIcon(category.symbol, size: 36).foregroundStyle(.white)
                }
            }
            .frame(width: 64, height: 64)
            .accessibilityHidden(true)
            Text(category.name)
                .font(.brand(.headline, .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, Spacing.md)
        .padding(.horizontal, Spacing.sm)
        .frame(maxWidth: .infinity)
        .background(category.browseColor, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Grade de categorias em 2 colunas, usada na Busca e na tela "Todas".
struct CategoryBrowseGrid: View {
    let categories: [Category]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.md), count: count),
                  spacing: Spacing.md) {
            ForEach(categories) { category in
                NavigationLink(value: category) { CategoryBrowseCard(category: category) }
                    .buttonStyle(.plain)
            }
        }
    }
}

/// Tela "Todas" as categorias, aberta pela última casa da grade da Início.
struct AllCategoriesView: View {
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        ScrollView {
            CategoryBrowseGrid(categories: catalog.categories)
                .padding(Spacing.md)
        }
        .background(Color.canvas)
        .navigationTitle("Categorias")
    }
}

#Preview {
    NavigationStack { AllCategoriesView() }.environment(CatalogStore())
}
