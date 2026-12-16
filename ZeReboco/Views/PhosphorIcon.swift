import SwiftUI

/// Ícones do app pelo pacote Phosphor Icons (licença MIT, docs/licencas/Phosphor-MIT.txt).
///
/// O código continua usando os nomes dos SF Symbols ("house.fill", "cart"...) como chave;
/// `PhIcon` troca pelo desenho do Phosphor guardado em Assets.xcassets/Phosphor
/// (SVG vetorial, modo template para pegar a cor do `foregroundStyle`).
/// Nome sem par no mapa cai no SF Symbol, para nunca ficar sem ícone.
/// Os ícones 3D das categorias (CategoryIcon) não passam por aqui.
enum Phosphor {
    /// SF Symbol → asset do Phosphor (regular, bold ou fill, conforme o original).
    static let assets: [String: String] = [
        "arrow.triangle.2.circlepath": "ph-arrows-clockwise",
        "banknote": "ph-money",
        "bell.badge.fill": "ph-bell-ringing-fill",
        "bicycle": "ph-moped-fill",
        "bolt": "ph-lightning",
        "bolt.car.fill": "ph-moped-fill",
        "bolt.fill": "ph-lightning-fill",
        "briefcase.fill": "ph-briefcase-fill",
        "camera.fill": "ph-camera-fill",
        "car.fill": "ph-truck-fill",
        "cart": "ph-shopping-cart",
        "cart.fill": "ph-shopping-cart-fill",
        "checkmark": "ph-check-bold",
        "checkmark.circle.fill": "ph-check-circle-fill",
        "chevron.down": "ph-caret-down-bold",
        "circle": "ph-circle",
        "clock": "ph-clock",
        "clock.badge.checkmark.fill": "ph-clock-countdown-fill",
        "creditcard": "ph-credit-card",
        "drop": "ph-drop",
        "drop.fill": "ph-drop-fill",
        "envelope": "ph-envelope",
        "exclamationmark.bubble": "ph-chat-centered-dots",
        "exclamationmark.circle": "ph-warning-circle",
        "exclamationmark.triangle": "ph-warning",
        "wifi.slash": "ph-wifi-slash",
        "tortoise.fill": "ph-cell-signal-low",
        "icloud.slash": "ph-cloud-slash",
        "exclamationmark.triangle.fill": "ph-warning-fill",
        "hammer": "ph-hammer",
        "hammer.fill": "ph-hammer-fill",
        "house.fill": "ph-house-fill",
        "leaf.fill": "ph-leaf-fill",
        "lightbulb.fill": "ph-lightbulb-fill",
        "list.bullet.rectangle.fill": "ph-receipt-fill",
        "location.fill": "ph-navigation-arrow-fill",
        "magnifyingglass": "ph-magnifying-glass",
        "mappin.and.ellipse": "ph-map-pin-area",
        "mappin.circle.fill": "ph-map-pin-fill",
        "minus": "ph-minus-bold",
        "minus.circle": "ph-minus-circle",
        "paintbrush": "ph-paint-brush",
        "paintbrush.fill": "ph-paint-brush-fill",
        "person.crop.circle.badge.exclamationmark": "ph-user-circle-dashed",
        "person.crop.circle.fill": "ph-user-circle-fill",
        "person.fill": "ph-user-fill",
        "phone.fill": "ph-phone-fill",
        "plus": "ph-plus-bold",
        "qrcode": "ph-qr-code",
        "questionmark.circle": "ph-question",
        "scooter": "ph-moped-fill",
        "screwdriver.fill": "ph-screwdriver-fill",
        "shippingbox": "ph-package",
        "shippingbox.fill": "ph-package-fill",
        "person": "ph-user-bold",
        "sparkles": "ph-sparkle-fill",
        "square.grid.2x2.fill": "ph-squares-four-fill",
        "star": "ph-star",
        "star.fill": "ph-star-fill",
        "storefront": "ph-storefront",
        "storefront.fill": "ph-storefront-fill",
        "text.bubble": "ph-chat-text",
        "trash": "ph-trash",
        "wrench.and.screwdriver.fill": "ph-wrench-fill",
        "xmark.circle.fill": "ph-x-circle-fill",
    ]

    static func asset(for systemName: String) -> String? { assets[systemName] }
}

/// Ícone Phosphor com tamanho em pontos, que acompanha o Dynamic Type.
struct PhIcon: View {
    let systemName: String
    var size: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    init(_ systemName: String, size: CGFloat = 20) {
        self.systemName = systemName
        self.size = size
    }

    var body: some View {
        if let asset = Phosphor.asset(for: systemName) {
            Image(asset)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: size * scale, height: size * scale)
        } else {
            Image(systemName: systemName)
                .font(.system(size: size * scale * 0.85))
                .frame(width: size * scale, height: size * scale)
        }
    }
}

extension Label where Title == Text, Icon == PhIcon {
    /// `Label("Carrinho", ph: "cart")`: igual a `Label(_:systemImage:)`, com ícone Phosphor.
    init(_ titleKey: LocalizedStringKey, ph systemName: String, size: CGFloat = 20) {
        self.init { Text(titleKey) } icon: { PhIcon(systemName, size: size) }
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, ph systemName: String, size: CGFloat = 20) {
        self.init { Text(title) } icon: { PhIcon(systemName, size: size) }
    }
}
