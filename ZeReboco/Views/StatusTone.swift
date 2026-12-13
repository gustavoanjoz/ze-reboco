import SwiftUI

/// Cor de cada estado: laranja = em andamento (acento), verde = sucesso, vermelho = erro/cancelado.
extension OrderStatus {
    var tone: Color {
        switch self {
        case .delivered: .success
        case .canceled: .danger
        default: .brand
        }
    }
}

extension MerchantStage {
    var tone: Color {
        switch self {
        case .delivered: .success
        case .canceled, .rejected: .danger
        case .unknown: .secondary
        default: .brand
        }
    }
}

/// Ícone dentro de um círculo suave, no estilo das listas de apps de banco.
struct IconBadge: View {
    let symbol: String
    var tone: Color = .primary
    var size: CGFloat = 40

    var body: some View {
        Circle()
            .fill(tone.opacity(0.14))
            .frame(width: size, height: size)
            .overlay {
                PhIcon(symbol, size: size * 0.5)
                    .foregroundStyle(tone)
            }
            .accessibilityHidden(true)
    }
}
