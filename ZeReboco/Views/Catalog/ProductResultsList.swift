import SwiftUI

/// Lista de produtos paginada pelo servidor (30 por vez, conforme a rolagem), usada na categoria
/// e na busca. Busca com espera de 300 ms depois da última tecla; com o catálogo de teste,
/// filtra no aparelho. Mostra carregando, vazio, falha e "Tentar de novo" no fim da lista.
struct ProductResultsList: View {
    let model: StoreCatalogModel
    let query: String
    let categoryID: String?
    /// Texto quando não há produto (sem busca digitada).
    var emptyTitle = "Nenhum produto por aqui"
    var emptyMessage = "Esta loja ainda não tem produtos nesta categoria."

    @Environment(CatalogStore.self) private var catalog
    @Environment(BackendStore.self) private var backend

    private var trimmed: String { query.trimmingCharacters(in: .whitespaces) }
    private var reloadKey: String { "\(model.store.id)|\(trimmed)|\(categoryID ?? "")" }

    var body: some View {
        List {
            if model.products.isEmpty && (model.isLoading || (model.nextOffset == 0 && model.error == nil)) {
                ProductRowsSkeleton()
            }
            ForEach(model.products) { product in
                NavigationLink(value: product) { ProductRow(product: product) }
                    .onAppear {
                        // Pede a próxima página um pouco antes do fim (5 itens), para não travar a rolagem.
                        if let index = model.products.firstIndex(where: { $0.id == product.id }),
                           index >= model.products.count - 5 {
                            Task { await loadMore() }
                        }
                    }
            }
            if model.isLoading && !model.products.isEmpty {
                HStack { Spacer(); ProgressView(); Spacer() }
                    .listRowSeparator(.hidden)
            } else if let error = model.error, !model.products.isEmpty {
                InlineErrorCard(message: (error as? LocalizedError)?.errorDescription ?? "Não deu para carregar mais.") {
                    await loadMore(retrying: true)
                }
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .overlay {
            if model.products.isEmpty {
                if model.isLoading {
                    EmptyView()
                } else if let error = model.error {
                    ErrorStateView(error: error) { await reload() }
                } else if !trimmed.isEmpty {
                    ContentUnavailableView.search(text: trimmed)
                } else if model.nextOffset == nil {
                    ContentUnavailableView {
                        Label(emptyTitle, ph: "shippingbox")
                    } description: {
                        Text(emptyMessage)
                    }
                }
            }
        }
        .refreshable { await reload() }
        .task(id: reloadKey) {
            if !trimmed.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            await reload()
        }
    }

    private func reload() async {
        await model.reload(query: trimmed, categoryID: categoryID, catalog: catalog, client: backend.client)
    }

    private func loadMore(retrying: Bool = false) async {
        await model.loadMore(query: trimmed, categoryID: categoryID, catalog: catalog,
                             client: backend.client, retrying: retrying)
    }
}
