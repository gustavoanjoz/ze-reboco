import Foundation

/// Loja do marketplace, como o app mostra na lista "Lojas perto de você", na tela da loja e no carrinho.
struct StoreInfo: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var district: String? = nil
    var city: String? = nil
    var distanceKm: Double? = nil
    var deliversHere: Bool = true
    var isOpen: Bool = true
    /// Prazo para mostrar: "35 min" (API) ou "20–35 min" (catálogo de teste).
    var etaText: String
    var deliveryFeeCents: Int
    var minOrderCents: Int = 0
    var freeDeliveryOverCents: Int? = nil
    /// Cor da loja ("#RRGGBB"), usada no avatar e na capa enquanto não há logo.
    var brandColorHex: String? = nil
    /// Foto/logo da loja (URL completa). Sem foto, o app desenha um logo com a cor e as iniciais.
    var logoURLString: String? = nil

    var logoURL: URL? { logoURLString.flatMap(URL.init(string:)) }

    var pricing: DeliveryPricing {
        DeliveryPricing(feeCents: deliveryFeeCents, freeFromCents: freeDeliveryOverCents,
                        minOrderCents: minOrderCents, eta: etaText)
    }

    /// "Pinheiros · 1,2 km"
    var placeLine: String {
        var parts: [String] = []
        if let district, !district.isEmpty { parts.append(district) }
        if let distanceKm {
            parts.append(distanceKm < 1 ? "\(Int((distanceKm * 1000).rounded())) m"
                         : distanceKm.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "pt_BR"))) + " km")
        }
        return parts.joined(separator: " · ")
    }

    var isSample: Bool { id == Self.sample.id }

    /// Loja do catálogo de teste (sem servidor).
    static let sample = StoreInfo(
        id: "catalogo-teste",
        name: SampleData.storeName.replacingOccurrences(of: " (catálogo de teste)", with: ""),
        district: "Catálogo de teste",
        etaText: SampleData.deliveryETA,
        deliveryFeeCents: SampleData.deliveryFeeCents,
        freeDeliveryOverCents: SampleData.freeDeliveryFromCents,
        brandColorHex: "#C73600"
    )
}

extension StoreInfo {
    init(api s: APIStore, client: APIClient) {
        self.init(id: s.id, name: s.name, district: s.district, city: s.city, distanceKm: s.distanceKm,
                  deliversHere: s.deliversHere ?? true, isOpen: s.isOpen, etaText: "\(s.etaMinutes) min",
                  deliveryFeeCents: s.deliveryFeeCents, minOrderCents: s.minOrderCents,
                  freeDeliveryOverCents: s.freeDeliveryOverCents, brandColorHex: s.brandColor,
                  logoURLString: s.logoUrl ?? s.logoKey.map { key in
                      // Chave do R2 ("lojas/x.jpg") vira /img/<chave>; URL completa (http/https) é usada como está.
                      key.hasPrefix("http") ? key : client.url("img/\(key)").absoluteString
                  })
    }
}
