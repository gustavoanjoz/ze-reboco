import Foundation

/// Tipo de local da entrega (campo `place_type` da API).
enum PlaceType: String, Codable, CaseIterable, Identifiable {
    case casa, obra, loja, outro

    var id: String { rawValue }

    var title: String {
        switch self {
        case .casa: "Casa"
        case .obra: "Obra"
        case .loja: "Loja"
        case .outro: "Outro"
        }
    }

    var symbol: String {
        switch self {
        case .casa: "house.fill"
        case .obra: "hammer.fill"
        case .loja: "storefront.fill"
        case .outro: "mappin.circle.fill"
        }
    }
}

struct Address: Identifiable, Hashable, Codable {
    var id = UUID()
    var label = "Casa"
    var placeType: PlaceType = .casa
    var cep = ""
    var street = ""
    var number = ""
    var complement = ""
    var neighborhood = ""
    var city = ""
    var state = ""
    /// Ponto de referência ("portão azul", "ao lado da padaria").
    var reference = ""
    /// Quem recebe a entrega. Vazio = o próprio cliente.
    var recipientName = ""
    var recipientPhone = ""
    /// Preenchidos ao enviar o endereço para o servidor (lote 7).
    var remoteID: String?
    var lat: Double?
    var lng: Double?

    init() {}

    /// Lê endereços salvos por versões antigas do app, que não tinham os campos novos.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? "Casa"
        placeType = try c.decodeIfPresent(PlaceType.self, forKey: .placeType)
            ?? PlaceType.allCases.first { $0.title == label } ?? .outro
        cep = try c.decodeIfPresent(String.self, forKey: .cep) ?? ""
        street = try c.decodeIfPresent(String.self, forKey: .street) ?? ""
        number = try c.decodeIfPresent(String.self, forKey: .number) ?? ""
        complement = try c.decodeIfPresent(String.self, forKey: .complement) ?? ""
        neighborhood = try c.decodeIfPresent(String.self, forKey: .neighborhood) ?? ""
        city = try c.decodeIfPresent(String.self, forKey: .city) ?? ""
        state = try c.decodeIfPresent(String.self, forKey: .state) ?? ""
        reference = try c.decodeIfPresent(String.self, forKey: .reference) ?? ""
        recipientName = try c.decodeIfPresent(String.self, forKey: .recipientName) ?? ""
        recipientPhone = try c.decodeIfPresent(String.self, forKey: .recipientPhone) ?? ""
        remoteID = try c.decodeIfPresent(String.self, forKey: .remoteID)
        lat = try c.decodeIfPresent(Double.self, forKey: .lat)
        lng = try c.decodeIfPresent(Double.self, forKey: .lng)
    }

    /// "Rua X, 123 - Apto 4"
    var firstLine: String {
        var line = "\(street), \(number)"
        if !complement.isEmpty { line += " - \(complement)" }
        return line
    }

    /// "Bairro, Cidade - UF"
    var secondLine: String {
        var parts: [String] = []
        if !neighborhood.isEmpty { parts.append(neighborhood) }
        if !city.isEmpty { parts.append(state.isEmpty ? city : "\(city) - \(state)") }
        return parts.joined(separator: ", ")
    }

    var formatted: String { [firstLine, secondLine].filter { !$0.isEmpty }.joined(separator: ", ") }

    var isValid: Bool {
        !street.trimmingCharacters(in: .whitespaces).isEmpty
            && !number.trimmingCharacters(in: .whitespaces).isEmpty
            && !neighborhood.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var symbol: String { placeType.symbol }
}

struct Profile: Codable, Hashable {
    var name = ""
    var phone = ""
    var email = ""

    var isEmpty: Bool { name.isEmpty && phone.isEmpty && email.isEmpty }
}
