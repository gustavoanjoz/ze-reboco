import SwiftUI

struct AddressRow: View {
    let address: Address
    var isSelected = false

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: address.symbol)
                .font(.title3)
                .foregroundStyle(Color.brand)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(address.label).font(.inter(.headline, .semibold))
                Text(address.firstLine).font(.inter(.subheadline))
                if !address.secondLine.isEmpty {
                    Text(address.secondLine).font(.inter(.footnote)).foregroundStyle(.secondary)
                }
                if !address.reference.isEmpty {
                    Text("Ref.: \(address.reference)").font(.inter(.footnote)).foregroundStyle(.secondary)
                }
                if !address.recipientName.isEmpty {
                    Label("Recebe: \(address.recipientName)", systemImage: "person.fill")
                        .font(.inter(.footnote))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.brandText)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
