import Foundation
import Observation

/// Perfil e endereços do usuário, guardados no aparelho.
/// SUPOSIÇÃO: sem login até o lote 7 (login por código no e-mail, via backend).
@Observable
final class AccountStore {
    private static let profileKey = "account.profile"
    private static let addressesKey = "account.addresses"
    private static let selectedKey = "account.selectedAddressID"

    var profile: Profile {
        didSet { Persistence.save(profile, key: Self.profileKey) }
    }

    private(set) var addresses: [Address] {
        didSet { Persistence.save(addresses, key: Self.addressesKey) }
    }

    var selectedAddressID: UUID? {
        didSet { Persistence.save(selectedAddressID, key: Self.selectedKey) }
    }

    init() {
        profile = Persistence.load(Profile.self, key: Self.profileKey) ?? Profile()
        addresses = Persistence.load([Address].self, key: Self.addressesKey) ?? []
        selectedAddressID = Persistence.load(UUID?.self, key: Self.selectedKey) ?? nil
    }

    var selectedAddress: Address? {
        addresses.first { $0.id == selectedAddressID } ?? addresses.first
    }

    func save(_ address: Address) {
        if let index = addresses.firstIndex(where: { $0.id == address.id }) {
            addresses[index] = address
        } else {
            addresses.append(address)
            selectedAddressID = address.id
        }
    }

    func delete(atOffsets offsets: IndexSet) {
        let removed = offsets.map { addresses[$0].id }
        addresses.remove(atOffsets: offsets)
        if let selected = selectedAddressID, removed.contains(selected) {
            selectedAddressID = addresses.first?.id
        }
    }
}
