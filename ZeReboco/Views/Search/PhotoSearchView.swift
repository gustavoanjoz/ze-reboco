import SwiftUI

/// Foto escolhida para buscar.
struct PhotoQuery: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Resultado da busca por foto: o que o iPhone reconheceu (termos tocáveis) e os produtos do catálogo.
struct PhotoSearchView: View {
    let query: PhotoQuery
    /// Toque num termo: fecha e busca por ele no campo da Busca.
    let onSearchTerm: (String) -> Void
    let onRetake: () -> Void

    @Environment(CatalogStore.self) private var catalog
    @Environment(\.dismiss) private var dismiss
    @State private var isReading = true
    @State private var terms: [String] = []
    @State private var products: [Product] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Spacing.md) {
                        Image(uiImage: query.image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(.separator), lineWidth: 0.5) }
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(headline).font(.brand(.headline))
                            Text(isReading ? "Olhando a foto e a embalagem…" : "Toque num termo para buscar por ele.")
                                .font(.inter(.footnote))
                                .foregroundStyle(.secondary)
                        }
                        if isReading { Spacer(); ProgressView() }
                    }
                    if !terms.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Spacing.sm) {
                                ForEach(terms, id: \.self) { term in
                                    Button {
                                        onSearchTerm(term)
                                        dismiss()
                                    } label: {
                                        Label(term, ph: "magnifyingglass")
                                            .font(.inter(.subheadline, .medium))
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, Spacing.md)
                                            .frame(minHeight: 36)
                                            .background(Color.surface, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: Spacing.sm, leading: Spacing.md, bottom: Spacing.sm, trailing: Spacing.md))
                    }
                }

                if !isReading {
                    if products.isEmpty {
                        Section {
                            ContentUnavailableView {
                                Label("Não achei esse produto", ph: "camera.fill")
                            } description: {
                                Text("Tente de mais perto, com a embalagem ou o nome virado para a câmera.")
                            } actions: {
                                Button("Tirar outra foto") {
                                    dismiss()
                                    onRetake()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                    } else {
                        Section("Pode ser um destes") {
                            ForEach(products) { product in
                                NavigationLink(value: product) { ProductRow(product: product) }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Busca por foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } }
            }
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
            .navigationDestination(for: StoreInfo.self) { StoreView(store: $0) }
        }
        .task { await analyze() }
    }

    private var headline: String {
        if isReading { return "Reconhecendo…" }
        if let first = terms.first { return "Parece ser: \(first)" }
        return "Não reconheci"
    }

    /// Junta o que o iPhone viu (objeto e texto) e pontua os produtos do catálogo.
    /// Texto da embalagem vale mais: nome e marca escritos são mais certeiros que o formato.
    private func analyze() async {
        let reading = await VisualSearch.read(query.image)
        var found: [String] = []
        var score: [String: Double] = [:]
        var byID: [String: Product] = [:]

        func consider(_ term: String, weight: Double) {
            let hits = catalog.search(term)
            guard !hits.isEmpty else { return }
            if !found.contains(term) { found.append(term) }
            for product in hits {
                byID[product.id] = product
                score[product.id, default: 0] += weight
            }
        }

        for word in reading.words.prefix(40) {
            consider(word, weight: 3)
            // "parafusos" → "parafuso": o catálogo costuma estar no singular.
            if word.hasSuffix("s"), word.count > 4 { consider(String(word.dropLast()), weight: 3) }
        }
        for (index, label) in reading.labels.enumerated() {
            for term in VisualSearch.terms(forLabel: label) {
                consider(term, weight: max(0.5, 2 - Double(index) * 0.15))
            }
        }

        terms = Array(found.prefix(8))
        products = score.sorted { $0.value > $1.value }.prefix(30).compactMap { byID[$0.key] }
        isReading = false
    }
}
