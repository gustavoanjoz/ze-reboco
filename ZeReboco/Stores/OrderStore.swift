import Foundation
import Observation

/// Pedidos feitos no app, guardados no aparelho.
/// SUPOSIÇÃO: o status avança sozinho a cada ~8 s, como simulação.
/// No lote 7 isso vira POST /v1/orders e o WebSocket /v1/orders/:id/live.
@Observable
@MainActor
final class OrderStore {
    private static let ordersKey = "orders.list"
    private static let nextNumberKey = "orders.nextNumber"

    private(set) var orders: [Order] {
        didSet { if persists { Persistence.save(orders, key: Self.ordersKey) } }
    }
    private var nextNumber: Int {
        didSet { if persists { Persistence.save(nextNumber, key: Self.nextNumberKey) } }
    }
    var stepInterval: Duration = .seconds(8)
    private let persists: Bool

    /// - Parameter persists: `false` em previews, para não mexer nos dados salvos.
    init(persists: Bool = true) {
        self.persists = persists
        orders = persists ? (Persistence.load([Order].self, key: Self.ordersKey) ?? []) : []
        nextNumber = persists ? (Persistence.load(Int.self, key: Self.nextNumberKey) ?? 1001) : 1001
        // Retoma a simulação dos pedidos que estavam em andamento quando o app fechou.
        for order in orders where order.status != .delivered {
            simulateProgress(of: order.id)
        }
    }

    @discardableResult
    func place(items: [CartItem], address: String, notes: String,
               payment: PaymentMethod, changeForCents: Int?, deliveryFeeCents: Int) -> Order {
        let order = Order(
            id: UUID(),
            number: nextNumber,
            createdAt: .now,
            items: items,
            address: address,
            notes: notes,
            payment: payment,
            changeForCents: changeForCents,
            deliveryFeeCents: deliveryFeeCents,
            status: .received
        )
        nextNumber += 1
        orders.insert(order, at: 0)
        simulateProgress(of: order.id)
        return order
    }

    func order(id: UUID) -> Order? {
        orders.first { $0.id == id }
    }

    var activeOrders: [Order] { orders.filter { $0.status != .delivered } }
    var pastOrders: [Order] { orders.filter { $0.status == .delivered } }

    private func simulateProgress(of id: UUID) {
        Task { [weak self] in
            while true {
                guard let interval = self?.stepInterval else { return }
                try? await Task.sleep(for: interval)
                guard let self, let index = self.orders.firstIndex(where: { $0.id == id }),
                      let next = OrderStatus(rawValue: self.orders[index].status.rawValue + 1) else { return }
                self.orders[index].status = next
            }
        }
    }
}
