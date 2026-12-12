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
            Text(product.formattedPrice)
                .font(.inter(.subheadline, .semibold))
                .foregroundStyle(.primary)
        }
        .frame(width: 120, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ProductCard(product: SampleData.products[0]).padding()
}
