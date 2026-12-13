import SwiftUI

/// Cartão de produto para carrosséis horizontais (destaques).
struct ProductCard: View {
    let product: Product

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ProductThumbnail(symbol: product.symbol, imageURL: product.imageURL, size: 120)
            Text(product.name)
                .font(.inter(.subheadline))
                .foregroundStyle(.primary)
                .lineLimit(3, reservesSpace: true)
                .multilineTextAlignment(.leading)
            PriceText(cents: product.priceCents, style: .body)
                .foregroundStyle(.primary)
        }
        .frame(width: 120, alignment: .leading)
        .card(padding: Spacing.sm)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ProductCard(product: SampleData.products[0]).padding()
}
