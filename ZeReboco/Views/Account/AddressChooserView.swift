import SwiftUI

/// Escolha rápida do endereço de entrega (barra "Entregar em" da Início).
struct AddressChooserView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var isAddingAddress = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(account.addresses) { address in
                    Button {
                        account.selectedAddressID = address.id
                        dismiss()
                    } label: {
                        AddressRow(address: address, isSelected: address.id == account.selectedAddress?.id)
                            .foregroundStyle(.primary)
                    }
                }
                Button {
                    isAddingAddress = true
                } label: {
                    Label("Adicionar endereço", systemImage: "plus")
                }
            }
            .navigationTitle("Entregar em")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
            .sheet(isPresented: $isAddingAddress) { AddressFormView() }
        }
        .presentationDetents([.medium, .large])
    }
}
