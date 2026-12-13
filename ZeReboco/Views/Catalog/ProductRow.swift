import SwiftUI

/// Linha de produto para listas (categoria, busca).
struct ProductRow: View {
    let product: Product

    var body: some View {
        HStack(spacing: Spacing.md) {
            ProductThumbnail(symbol: product.symbol, imageURL: product.imageURL)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(product.name)
                    .font(.inter(.body))
                    .lineLimit(2)
                PriceText(cents: product.priceCents, style: .subheadline)
                    .font(.inter(.subheadline, .semibold))
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    List { ProductRow(product: SampleData.products[0]) }
}
