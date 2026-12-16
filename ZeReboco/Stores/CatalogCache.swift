import Foundation

/// Último catálogo que veio do servidor, guardado no aparelho.
/// Com ele, o app abre na hora (mesmo sem internet) e atualiza por trás.
struct CatalogSnapshot: Codable {
    static let version = 1

    var version = Self.version
    /// Servidor + endereço de entrega: catálogo de outro endereço não serve.
    var key: String
    var savedAt: Date
    var store: StoreInfo
    var categories: [Category]
    var allCategories: [Category]
    var products: [Product]
    var nearby: [StoreInfo]
    var point: [Double]
}

enum CatalogCache {
    private static var fileURL: URL {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "catalog-cache.json")
    }

    /// Lê o catálogo salvo, se for do mesmo servidor e endereço e da versão atual do formato.
    static func load(key: String) async -> CatalogSnapshot? {
        await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: fileURL),
                  let snapshot = try? JSONDecoder().decode(CatalogSnapshot.self, from: data),
                  snapshot.version == CatalogSnapshot.version, snapshot.key == key else { return nil }
            return snapshot
        }.value
    }

    /// Grava fora da thread principal (o catálogo pode ter centenas de produtos).
    static func save(_ snapshot: CatalogSnapshot) {
        Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: fileURL, options: [.atomic])
        }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
