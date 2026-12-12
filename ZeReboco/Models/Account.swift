import Foundation

struct Address: Identifiable, Hashable, Codable {
    var id = UUID()
    var label = "Casa"
    var cep = ""
    var street = ""
    var number = ""
    var complement = ""
    var neighborhood = ""
    var city = ""
    var state = ""
    /// Preenchidos ao enviar o endereço para o servidor (lote 7).
    var remoteID: String?
    var lat: Double?
    var lng: Double?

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

    static let labelSuggestions = ["Casa", "Trabalho", "Obra"]

    var symbol: String {
        switch label {
        case "Casa": "house.fill"
        case "Trabalho": "briefcase.fill"
        case "Obra": "hammer.fill"
        default: "mappin.circle.fill"
        }
    }
}

struct Profile: Codable, Hashable {
    var name = ""
    var phone = ""
    var email = ""

    var isEmpty: Bool { name.isEmpty && phone.isEmpty && email.isEmpty }
}
