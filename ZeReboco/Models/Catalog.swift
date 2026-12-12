import Foundation

struct Category: Identifiable, Hashable {
    let id: String
    let name: String
    /// Nome de um SF Symbol, usado como imagem até termos fotos reais.
    let symbol: String
}

struct Product: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let detail: String
    let unit: String
    /// Preço em centavos, igual ao contrato da API (/v1) do backend.
    let priceCents: Int
    let categoryID: String
    let symbol: String
    /// Caminho da foto na CDN (relativo a `SampleData.imageBaseURL`). Sem foto, usa o `symbol`.
    var imagePath: String? = nil
    var isFeatured: Bool = false
    /// URL completa da foto (produtos vindos da API).
    var imageURLString: String? = nil

    var formattedPrice: String { Money.format(cents: priceCents) }

    var imageURL: URL? {
        if let imageURLString { return URL(string: imageURLString) }
        return imagePath.map { SampleData.imageBaseURL.appending(path: $0) }
    }
}

enum Money {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale(identifier: "pt_BR")
        f.currencyCode = "BRL"
        return f
    }()

    static func format(cents: Int) -> String {
        formatter.string(from: NSDecimalNumber(value: Double(cents) / 100)) ?? "R$ 0,00"
    }
}
