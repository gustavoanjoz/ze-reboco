import CoreLocation
import Foundation

/// "Usar minha localização": pega a posição atual uma vez e transforma em endereço
/// pelo próprio iPhone (CLGeocoder, grátis, sem chave). Pede permissão "durante o uso".
@MainActor
enum LocationService {
    enum LocationError: LocalizedError {
        case denied, unavailable, notFound

        var errorDescription: String? {
            switch self {
            case .denied: "Sem permissão de localização. Libere em Ajustes > Zé Reboco > Localização."
            case .unavailable: "Não conseguimos achar sua localização agora. Tente de novo ou digite o CEP."
            case .notFound: "Não achamos um endereço para essa localização. Digite o CEP."
            }
        }
    }

    /// Endereço preenchido a partir da posição atual (rua, número, bairro, cidade, UF, CEP e coordenadas).
    static func currentAddress(base: Address) async throws -> Address {
        let location = try await currentLocation()
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "pt_BR"))
        guard let place = placemarks?.first else { throw LocationError.notFound }
        var address = base
        address.street = place.thoroughfare ?? address.street
        address.number = place.subThoroughfare ?? ""
        address.neighborhood = place.subLocality ?? address.neighborhood
        address.city = place.locality ?? address.city
        address.state = place.administrativeArea ?? address.state
        address.cep = place.postalCode ?? address.cep
        address.lat = location.coordinate.latitude
        address.lng = location.coordinate.longitude
        address.remoteID = nil
        return address
    }

    private static func currentLocation() async throws -> CLLocation {
        // A sessão pede a permissão "durante o uso" na primeira vez (iOS 18).
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        let deadline = Date().addingTimeInterval(15)
        for try await update in CLLocationUpdate.liveUpdates() {
            if update.authorizationDenied || update.authorizationDeniedGlobally { throw LocationError.denied }
            if let location = update.location, location.horizontalAccuracy >= 0, location.horizontalAccuracy < 100 {
                return location
            }
            if Date() > deadline {
                if let location = update.location { return location }
                throw LocationError.unavailable
            }
        }
        throw LocationError.unavailable
    }
}
