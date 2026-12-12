import Foundation

/// O que fazer se faltar um item na loja. Valores iguais a `substitution_policy` da API /v1.
enum SubstitutionPolicy: String, CaseIterable, Identifiable, Codable {
    case call
    case similar
    case remove

    var id: String { rawValue }

    var title: String {
        switch self {
        case .call: "Me avisar antes"
        case .similar: "Trocar por similar"
        case .remove: "Tirar o item"
        }
    }

    var detail: String {
        switch self {
        case .call: "A loja liga ou manda mensagem antes de mudar algo."
        case .similar: "Mesma medida e função, outra marca. Diferença de preço ajustada na entrega."
        case .remove: "O item sai do pedido e do valor."
        }
    }

    var symbol: String {
        switch self {
        case .call: "phone.fill"
        case .similar: "arrow.triangle.2.circlepath"
        case .remove: "minus.circle"
        }
    }
}

/// Tipo de problema reportado no pedido. Valores iguais a `kind` de POST /v1/orders/:id/issues.
enum IssueKind: String, CaseIterable, Identifiable, Codable {
    case missingItem = "missing_item"
    case wrongItem = "wrong_item"
    case damaged
    case late
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .missingItem: "Faltou item"
        case .wrongItem: "Item errado"
        case .damaged: "Chegou danificado"
        case .late: "Atrasou"
        case .other: "Outro problema"
        }
    }
}

/// Veículo decidido pelo servidor pelo peso e pela maior medida do carrinho.
enum DeliveryVehicle: String, Codable {
    case moto
    case carro

    var title: String { self == .moto ? "Vai de moto" : "Vai de carro" }
    var symbol: String { self == .moto ? "scooter" : "car.fill" }
}

enum DeliveryTime {
    private static let isoFull: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoPlain = ISO8601DateFormatter()

    /// Lê as datas ISO 8601 da API (com ou sem milissegundos).
    static func parse(_ text: String?) -> Date? {
        guard let text else { return nil }
        return isoFull.date(from: text) ?? isoPlain.date(from: text)
    }

    /// "14:40", no fuso e no formato do aparelho.
    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// Prazo do modo offline: o maior número da faixa "30-45 min" a partir de agora.
    static func offlinePromise(eta: String, from start: Date = .now) -> Date? {
        let minutes = eta.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }.max()
        return minutes.map { start.addingTimeInterval(TimeInterval($0 * 60)) }
    }

    /// Texto dos `problems` da cotação.
    static func problemMessage(_ code: String) -> String {
        switch code {
        case "store_closed": "A loja está fechada agora."
        case "too_big_for_delivery": "Algum item é grande ou pesado demais para a entrega desta loja."
        case "out_of_stock": "Um dos produtos acabou no estoque. Ajuste o carrinho."
        case "below_min_order": "O pedido não atingiu o valor mínimo da loja."
        default: "A loja não consegue atender este pedido agora (\(code))."
        }
    }
}
