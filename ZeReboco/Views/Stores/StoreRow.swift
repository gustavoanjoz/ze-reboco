import SwiftUI

/// Linha de loja na lista "Lojas perto de você": avatar, nome, bairro e distância, prazo e taxa.
struct StoreRow: View {
    let store: StoreInfo

    var body: some View {
        HStack(spacing: Spacing.md) {
            StoreAvatar(name: store.name, colorHex: store.brandColorHex, size: 52)
                .saturation(store.isOpen ? 1 : 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.name)
                    .font(.inter(.body, .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if !store.placeLine.isEmpty {
                    Text(store.placeLine)
                        .font(.inter(.footnote))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                StoreStatusLine(store: store)
            }
            Spacer(minLength: 0)
            PhIcon("chevron.right", size: 12).foregroundStyle(.tertiary)
        }
        .padding(.vertical, Spacing.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "35 min · Entrega R$ 6,99", ou o motivo de não dar para pedir (fechada, não entrega aqui).
struct StoreStatusLine: View {
    let store: StoreInfo

    var body: some View {
        Group {
            if !store.isOpen {
                Label("Fechada agora", ph: "clock", size: 13)
                    .foregroundStyle(.secondary)
            } else if !store.deliversHere {
                Label("Não entrega no seu endereço", ph: "exclamationmark.circle", size: 13)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: Spacing.xs) {
                    Label(store.etaText, ph: "clock", size: 13)
                    Text("·")
                    Text(store.deliveryFeeCents == 0 ? "Entrega grátis" : "Entrega \(Money.format(cents: store.deliveryFeeCents))")
                        .foregroundStyle(store.deliveryFeeCents == 0 ? AnyShapeStyle(Color.success) : AnyShapeStyle(.secondary))
                }
                .foregroundStyle(.secondary)
            }
        }
        .font(.inter(.footnote, .medium))
        .labelStyle(.titleAndIcon)
    }
}
