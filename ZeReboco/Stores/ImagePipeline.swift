import CryptoKit
import ImageIO
import UIKit

/// Carregador de fotos do app, no lugar do AsyncImage (que não guarda nada e decodifica a foto
/// em tamanho cheio).
///
/// - Reduz cada foto ao tamanho em que aparece na tela (ImageIO, fora da thread principal):
///   uma foto 1200×1200 num card de 120 pt ocupa ~0,5 MB em vez de ~5,8 MB de memória.
/// - Cache em memória (fotos já reduzidas) e em disco (arquivo original, até 150 MB),
///   então rolar a lista de volta ou abrir o app sem internet não baixa de novo.
/// - Dois pedidos da mesma foto ao mesmo tempo viram um só download.
actor ImagePipeline {
    static let shared = ImagePipeline()

    /// Fotos prontas para desenhar, por URL + tamanho. NSCache é seguro entre threads e
    /// se esvazia sozinho quando o iPhone fica sem memória.
    nonisolated static let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    private static let diskLimit = 150 * 1024 * 1024
    private let folder: URL
    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    /// Sessão sem o cache HTTP do sistema: o disco já é cuidado aqui (evita guardar duas vezes).
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20
        config.httpMaximumConnectionsPerHost = 4
        return URLSession(configuration: config)
    }()

    init() {
        folder = URL.cachesDirectory.appending(path: "images", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Task.detached(priority: .background) { [folder] in Self.trimDisk(folder) }
    }

    nonisolated static func key(_ url: URL, pixels: Int) -> NSString { "\(url.absoluteString)#\(pixels)" as NSString }

    /// Foto já reduzida que está na memória (para desenhar sem piscar ao voltar na lista).
    nonisolated static func cached(_ url: URL, pixels: Int) -> UIImage? {
        memory.object(forKey: key(url, pixels: pixels))
    }

    /// Foto reduzida para caber em `pixels` × `pixels`. nil quando não deu para baixar.
    func image(for url: URL, pixels: Int) async -> UIImage? {
        let key = Self.key(url, pixels: pixels)
        if let image = Self.memory.object(forKey: key) { return image }
        if let task = inFlight[key as String] { return await task.value }

        // Fora do actor: baixar e decodificar várias fotos ao mesmo tempo, sem fila única.
        let task = Task<UIImage?, Never>.detached(priority: .userInitiated) { [folder, session] in
            let file = folder.appending(path: Self.fileName(for: url))
            var data = try? Data(contentsOf: file)
            if data == nil {
                guard let (downloaded, response) = try? await session.data(from: url),
                      let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
                else { return nil }
                data = downloaded
                try? downloaded.write(to: file, options: .atomic)
            } else {
                // Marca como usado agora (a limpeza apaga primeiro os mais antigos).
                try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
            }
            guard let data, let image = Self.downsample(data, maxPixels: pixels) else { return nil }
            Self.memory.setObject(image, forKey: key, cost: Self.cost(of: image))
            return image
        }
        inFlight[key as String] = task
        let image = await task.value
        inFlight[key as String] = nil
        return image
    }

    // MARK: Ajudantes

    private static func fileName(for url: URL) -> String {
        SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// Decodifica já no tamanho final (não carrega a foto inteira na memória).
    static func downsample(_ data: Data, maxPixels: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(maxPixels, 1),
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func cost(of image: UIImage) -> Int {
        guard let cgImage = image.cgImage else { return 1 }
        return cgImage.bytesPerRow * cgImage.height
    }

    /// Mantém a pasta abaixo do limite, apagando as fotos usadas há mais tempo.
    private static func trimDisk(_ folder: URL) {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: .skipsHiddenFiles) else { return }
        var entries = files.compactMap { url -> (url: URL, size: Int, date: Date)? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(0) { $0 + $1.size }
        guard total > diskLimit else { return }
        entries.sort { $0.date < $1.date }
        for entry in entries where total > diskLimit * 8 / 10 {
            try? FileManager.default.removeItem(at: entry.url)
            total -= entry.size
        }
    }
}
