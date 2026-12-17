import Foundation
import Observation

enum AppTab: Hashable {
    case home, search, cart, orders, account
}

/// Estado de navegação compartilhado: aba atual e pilha da aba Pedidos.
/// Usado para levar ao acompanhamento logo depois de fazer o pedido.
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var ordersPath: [UUID] = []

    func showOrder(_ id: UUID) {
        selectedTab = .orders
        ordersPath = [id]
    }
}
