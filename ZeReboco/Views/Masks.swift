import SwiftUI

/// Máscaras dos campos de texto. Regra de design: todo campo com formato conhecido é formatado
/// enquanto a pessoa digita (veja docs/DESIGN.md).
enum Mask {
    /// Celular ou fixo com DDD: "(11) 98765-4321" / "(11) 3456-7890".
    case phone
    /// "01001-000"
    case cep
    /// Só números, até `n` dígitos (códigos).
    case digits(Int)
    /// Dinheiro digitado da direita para a esquerda: "2" → "R$ 0,02", "20000" → "R$ 200,00".
    case money
    /// Sigla de estado: duas letras maiúsculas.
    case uf
    /// E-mail ou celular no mesmo campo: se só tem números, vira celular; senão fica como está.
    case emailOrPhone

    func apply(_ text: String) -> String {
        switch self {
        case .phone:
            return Self.formatPhone(String(Contact.digits(text).prefix(11)))
        case .cep:
            let d = String(text.filter(\.isNumber).prefix(8))
            return d.count > 5 ? "\(d.prefix(5))-\(d.dropFirst(5))" : d
        case .digits(let n):
            return String(text.filter(\.isNumber).prefix(n))
        case .money:
            let d = text.filter(\.isNumber).drop { $0 == "0" }
            guard !d.isEmpty, let cents = Int(String(d.prefix(9))) else { return "" }
            return Money.format(cents: cents)
        case .uf:
            return String(text.filter(\.isLetter).prefix(2)).uppercased()
        case .emailOrPhone:
            let trimmed = text.trimmingCharacters(in: .whitespaces)
            let looksLikePhone = !trimmed.isEmpty && trimmed.allSatisfy { $0.isNumber || " ()-+".contains($0) }
            return looksLikePhone ? Mask.phone.apply(trimmed) : text
        }
    }

    /// Valor em centavos de um campo `.money`.
    static func cents(fromMoney text: String) -> Int? {
        let d = text.filter(\.isNumber)
        return d.isEmpty ? nil : Int(d)
    }

    /// Formata enquanto digita, inclusive números incompletos: "(11) 9876".
    private static func formatPhone(_ d: String) -> String {
        guard !d.isEmpty else { return "" }
        let chars = Array(d)
        if chars.count <= 2 { return "(\(d)" }
        let ddd = String(chars[0..<2])
        let rest = Array(chars[2...])
        let split = chars.count == 11 ? 5 : 4
        if rest.count <= split { return "(\(ddd)) \(String(rest))" }
        return "(\(ddd)) \(String(rest[0..<split]))-\(String(rest[split...]))"
    }
}

extension View {
    /// Aplica a máscara no texto sempre que ele muda.
    func mask(_ mask: Mask, _ text: Binding<String>) -> some View {
        onChange(of: text.wrappedValue, initial: true) { _, new in
            let formatted = mask.apply(new)
            if formatted != new { text.wrappedValue = formatted }
        }
    }
}
