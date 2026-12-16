import PhotosUI
import SwiftUI

/// Aba Busca no estilo do Spotify: antes de tocar no campo, a tela já mostra buscas populares,
/// produtos em alta e as categorias em cartões coloridos. Ao tocar, vira lista de sugestões;
/// ao digitar, mostra os resultados.
struct SearchView: View {
    @Environment(CatalogStore.self) private var catalog
    @State private var query = ""
    @State private var isChoosingPhoto = false
    @State private var isShowingCamera = false
    @State private var isShowingLibrary = false
    @State private var pickedItem: PhotosPickerItem?
    @State private var photoQuery: PhotoQuery?
    /// Foto da câmera: só abre o resultado depois que a câmera fechou (duas telas ao mesmo tempo falham).
    @State private var cameraPhoto: PhotoQuery?

    private var hasCamera: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            SearchContent(query: $query)
                .background(Color.canvas)
                .navigationTitle("Buscar")
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                            prompt: "O que falta na obra?")
                .autocorrectionDisabled()
                .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
                .navigationDestination(for: Category.self) { CategoryView(category: $0) }
                .navigationDestination(for: StoreInfo.self) { StoreView(store: $0) }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            if hasCamera { isChoosingPhoto = true } else { isShowingLibrary = true }
                        } label: {
                            Label("Buscar por foto", ph: "camera.fill")
                        }
                    }
                }
                .confirmationDialog("Buscar por foto", isPresented: $isChoosingPhoto, titleVisibility: .visible) {
                    Button("Tirar foto") { isShowingCamera = true }
                    Button("Escolher da galeria") { isShowingLibrary = true }
                    Button("Cancelar", role: .cancel) {}
                } message: {
                    Text("Fotografe a peça ou a embalagem. O reconhecimento acontece no seu iPhone.")
                }
                .fullScreenCover(isPresented: $isShowingCamera, onDismiss: {
                    photoQuery = cameraPhoto
                    cameraPhoto = nil
                }) {
                    CameraPicker(selfie: false) { cameraPhoto = PhotoQuery(image: $0) }
                        .ignoresSafeArea()
                }
                .photosPicker(isPresented: $isShowingLibrary, selection: $pickedItem, matching: .images)
                .onChange(of: pickedItem) { _, item in
                    guard let item else { return }
                    Task {
                        // Foto da galeria pode ter 48 MP: reduz antes de reconhecer (menos memória, mesmo resultado).
                        if let data = try? await item.loadTransferable(type: Data.self),
                           let image = ImagePipeline.downsample(data, maxPixels: 1600) {
                            photoQuery = PhotoQuery(image: image)
                        }
                        pickedItem = nil
                    }
                }
                .sheet(item: $photoQuery) { photo in
                    PhotoSearchView(query: photo) { term in
                        query = term
                    } onRetake: {
                        Task {
                            try? await Task.sleep(for: .milliseconds(600))
                            if hasCamera { isShowingCamera = true } else { isShowingLibrary = true }
                        }
                    }
                }
        }
    }
}

/// Separado para ler `isSearching`, que só existe dentro da view com `.searchable`.
private struct SearchContent: View {
    @Binding var query: String
    @Environment(CatalogStore.self) private var catalog
    @Environment(\.isSearching) private var isSearching

    /// Resultados vêm do servidor, 30 por vez (o app não guarda o catálogo inteiro).
    @State private var results: StoreCatalogModel?

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        if !trimmedQuery.isEmpty {
            Group {
                if let results, results.store.id == catalog.store.id {
                    ProductResultsList(model: results, query: trimmedQuery, categoryID: nil)
                } else {
                    Color.clear.onAppear { results = StoreCatalogModel(store: catalog.store) }
                }
            }
        } else if isSearching {
            suggestionList
        } else {
            browse
        }
    }

    /// Campo focado e vazio: sugestões de busca e categorias em lista.
    private var suggestionList: some View {
        List {
            Section("Sugestões") {
                ForEach(catalog.searchSuggestions, id: \.self) { term in
                    Button { query = term } label: {
                        Label(term, ph: "magnifyingglass").foregroundStyle(.primary)
                    }
                }
            }
            Section("Categorias") {
                ForEach(catalog.categories) { category in
                    NavigationLink(value: category) {
                        Label {
                            Text(category.name)
                        } icon: {
                            CategoryIcon(category: category, size: 30)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    /// Antes de tocar no campo: populares, em alta e navegar por categorias.
    private var browse: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                section("Buscas populares") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.sm) {
                            ForEach(catalog.searchSuggestions, id: \.self) { term in
                                Button { query = term } label: {
                                    Text(term)
                                        .font(.inter(.subheadline, .medium))
                                        .foregroundStyle(.primary)
                                        .padding(.horizontal, Spacing.md)
                                        .frame(minHeight: 36)
                                        .background(Color.surface, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Spacing.md)
                    }
                }
                if !catalog.featured.isEmpty {
                    section("Em alta") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: Spacing.md) {
                                ForEach(catalog.featured) { product in
                                    NavigationLink(value: product) { ProductCard(product: product) }
                                        .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, Spacing.md)
                        }
                    }
                }
                section("Navegar por categorias") {
                    CategoryBrowseGrid(categories: catalog.categories)
                        .padding(.horizontal, Spacing.md)
                }
            }
            .padding(.vertical, Spacing.sm)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .font(.brand(.title3))
                .padding(.horizontal, Spacing.md)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

#Preview {
    SearchView().environment(CartStore(persists: false)).environment(CatalogStore())
}
