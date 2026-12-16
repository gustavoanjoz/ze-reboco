import SwiftUI

/// Esqueletos de carregamento: a tela já mostra o formato do que vem (linhas, cards, categorias)
/// em cinza com um brilho passando. Em internet lenta parece mais rápido que um spinner sozinho
/// e não faz a tela pular quando o conteúdo chega.
extension Product {
    /// Produto de mentira só para desenhar o esqueleto (com `.redacted`).
    static func placeholder(_ index: Int) -> Product {
        Product(id: "placeholder-\(index)", name: "Carregando nome do produto", detail: "", unit: "un",
                priceCents: 1990, categoryID: "", symbol: "shippingbox")
    }
}

/// Brilho que passa da esquerda para a direita. Parado quando "Reduzir movimento" está ligado.
private struct Shimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, .white.opacity(0.35), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.6)
                            .offset(x: phase * geo.size.width * 1.6)
                    }
                    .mask(content)
                    .allowsHitTesting(false)
                }
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1 }
            }
            .accessibilityLabel("Carregando")
    }
}

extension View {
    /// Esqueleto: mostra a view em cinza (redacted) com brilho.
    func skeleton() -> some View {
        redacted(reason: .placeholder)
            .modifier(Shimmer())
            .allowsHitTesting(false)
    }
}

/// Linhas de produto em esqueleto (primeira página de categoria, busca e loja).
struct ProductRowsSkeleton: View {
    var count = 6

    var body: some View {
        ForEach(0..<count, id: \.self) { index in
            ProductRow(product: .placeholder(index))
                .skeleton()
                .listRowSeparator(.hidden)
        }
    }
}

/// Carrossel de cards em esqueleto (seções da Início).
struct ProductCardsSkeleton: View {
    var count = 4

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Spacing.md) {
                ForEach(0..<count, id: \.self) { index in
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Color(.secondarySystemFill))
                            .frame(width: 120, height: 120)
                        Text("Carregando nome do produto").font(.inter(.subheadline)).lineLimit(2)
                        Text("R$ 19,90").font(.inter(.body))
                    }
                    .frame(width: 120, alignment: .leading)
                    .card(padding: Spacing.sm)
                }
            }
            .padding(.horizontal, Spacing.md)
        }
        .scrollDisabled(true)
        .skeleton()
    }
}

/// Início em esqueleto: grade de categorias e dois carrosséis.
struct HomeSkeleton: View {
    let columns: [GridItem]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            LazyVGrid(columns: columns, spacing: Spacing.md) {
                ForEach(0..<(columns.count * 2), id: \.self) { _ in
                    VStack(spacing: Spacing.xs) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(.secondarySystemFill))
                            .aspectRatio(1, contentMode: .fit)
                        Text("Categoria").font(.inter(.caption))
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
            .skeleton()
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("Destaques da loja").font(.brand(.title3))
                        .padding(.horizontal, Spacing.md)
                        .skeleton()
                    ProductCardsSkeleton()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Carregando a Início")
    }
}
