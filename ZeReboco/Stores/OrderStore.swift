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
        for order in orders where !order.status.isFinished && order.remoteID == nil {
            simulateProgress(of: order.id)
        }
    }

    @discardableResult
    func place(items: [CartItem], address: String, notes: String,
               payment: PaymentMethod, changeForCents: Int?, deliveryFeeCents: Int,
               substitution: SubstitutionPolicy = .call, promisedAt: Date? = nil) -> Order {
        var order = Order(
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
        order.substitution = substitution
        order.promisedAt = promisedAt
        nextNumber += 1
        orders.insert(order, at: 0)
        simulateProgress(of: order.id)
        return order
    }

    func order(id: UUID) -> Order? {
        orders.first { $0.id == id }
    }

    var activeOrders: [Order] { orders.filter { !$0.status.isFinished } }
    var pastOrders: [Order] { orders.filter { $0.status.isFinished } }

    private func simulateProgress(of id: UUID) {
        Task { [weak self] in
            while true {
                guard let interval = self?.stepInterval else { return }
                try? await Task.sleep(for: interval)
                guard let self, let index = self.orders.firstIndex(where: { $0.id == id }),
                      let step = OrderStatus.steps.firstIndex(of: self.orders[index].status),
                      step + 1 < OrderStatus.steps.count else { return }
                self.orders[index].status = OrderStatus.steps[step + 1]
            }
        }
    }

    // MARK: Pedidos no servidor (lote 7)

    /// O que o app lembra de um pedido que pode ter sido criado sem a resposta chegar.
    struct PendingOrderCheck: Equatable {
        let storeID: String
        let items: [CartItem]
        let startedAt: Date

        /// Produto → quantidade, para comparar com o pedido do servidor.
        var signature: [String: Int] {
            Dictionary(items.map { ($0.product.id, $0.quantity) }, uniquingKeysWith: +)
        }
    }

    enum OrderCheckError: LocalizedError {
        case uncertain

        var errorDescription: String? {
            "A internet caiu e não sabemos se o pedido chegou à loja. Quando a conexão voltar, toque em \"Conferir pedido\" antes de pedir de novo."
        }
    }

    private var liveTasks: [UUID: URLSessionWebSocketTask] = [:]

    /// Cria o pedido na API (POST /v1/orders) e passa a acompanhar o status ao vivo.
    func placeRemote(items: [CartItem], address: Address, notes: String, payment: PaymentMethod,
                     changeForCents: Int?, substitution: SubstitutionPolicy = .call,
                     storeID: String, storeName: String, client: APIClient) async throws -> Order {
        guard let addressID = address.remoteID else { throw APIError.notLoggedIn }
        let body = OrderBody(storeId: storeID, addressId: addressID, paymentMethod: payment.apiValue,
                             items: items.map { .init(productId: $0.product.id, qty: $0.quantity) },
                             changeForCents: changeForCents, notes: notes.isEmpty ? nil : notes,
                             substitutionPolicy: substitution.rawValue)
        let startedAt = Date()
        let created: OrderCreatedResponse
        do {
            created = try await client.send("POST", "v1/orders", body: body)
        } catch let error as APIError where error.isConnectivity {
            // A internet caiu depois de enviar: o pedido pode ter sido criado sem a resposta chegar.
            // Confere no servidor antes de deixar pedir de novo (evita pedido duplicado).
            let check = PendingOrderCheck(storeID: storeID, items: items, startedAt: startedAt)
            if let found = try await findPlaced(check, client: client) {
                return adopt(found, items: items, address: address, notes: notes, payment: payment,
                             changeForCents: changeForCents, substitution: substitution, storeName: storeName, client: client)
            }
            throw error
        }
        return adopt(.init(id: created.id, status: created.status, deliveryFeeCents: created.deliveryFeeCents,
                           promisedAt: created.promisedAt, vehicle: created.vehicle, items: []),
                     items: items, address: address, notes: notes, payment: payment,
                     changeForCents: changeForCents, substitution: substitution, storeName: storeName, client: client)
    }

    /// Guarda o pedido criado no servidor e passa a acompanhar o status ao vivo.
    func adopt(_ remote: APIOrderDetail, items: [CartItem], address: Address, notes: String, payment: PaymentMethod,
               changeForCents: Int?, substitution: SubstitutionPolicy, storeName: String, client: APIClient) -> Order {
        if let existing = orders.first(where: { $0.remoteID == remote.id }) { return existing }
        var order = Order(
            id: UUID(),
            number: nextNumber,
            createdAt: .now,
            items: items,
            address: address.formatted,
            notes: notes,
            payment: payment,
            changeForCents: changeForCents,
            deliveryFeeCents: remote.deliveryFeeCents ?? 0,
            status: OrderStatus(apiValue: remote.status) ?? .received,
            remoteID: remote.id,
            storeName: storeName
        )
        order.promisedAt = DeliveryTime.parse(remote.promisedAt)
        order.vehicle = remote.vehicle.flatMap(DeliveryVehicle.init(rawValue:))
        order.substitution = substitution
        nextNumber += 1
        orders.insert(order, at: 0)
        connectLive(order, client: client)
        return order
    }

    /// Procura, nos pedidos recentes da conta, um pedido desta loja com os mesmos itens, criado
    /// depois que a pessoa tocou em "Fazer pedido". nil = o pedido não foi criado (pode pedir de novo).
    /// Se nem a conferência conseguir falar com o servidor, lança `OrderCheckError.uncertain`.
    func findPlaced(_ check: PendingOrderCheck, client: APIClient) async throws -> APIOrderDetail? {
        let list: OrdersListResponse
        do {
            list = try await client.send("GET", "v1/orders")
        } catch let error as APIError where error.isConnectivity {
            throw OrderCheckError.uncertain
        }
        let known = Set(orders.compactMap(\.remoteID))
        // Folga de 10 min para o relógio do iPhone diferente do servidor.
        let earliest = check.startedAt.addingTimeInterval(-600)
        let candidates = list.orders.filter { summary in
            summary.storeId == check.storeID && !known.contains(summary.id)
                && summary.status != "canceled" && summary.status != "rejected"
                && (DeliveryTime.parse(summary.createdAt).map { $0 >= earliest } ?? true)
        }
        let wanted = check.signature
        for summary in candidates.prefix(3) {
            do {
                let detail: OrderDetailResponse = try await client.send("GET", "v1/orders/\(summary.id)")
                let signature = Dictionary(detail.order.items.map { ($0.productId, $0.qty) }, uniquingKeysWith: +)
                if signature == wanted { return detail.order }
            } catch let error as APIError where error.isConnectivity {
                throw OrderCheckError.uncertain
            }
        }
        return nil
    }

    /// Ao abrir o app: atualiza o status dos pedidos do servidor e reconecta o acompanhamento ao vivo.
    func resumeRemote(client: APIClient) async {
        for order in orders where order.remoteID != nil && !order.status.isFinished {
            if let remoteID = order.remoteID,
               let response: OrderStatusResponse = try? await client.send("GET", "v1/orders/\(remoteID)") {
                update(order.id, apiStatus: response.order.status)
            }
            if let current = self.order(id: order.id), !current.status.isFinished {
                connectLive(current, client: client)
            }
        }
    }

    private func update(_ id: UUID, apiStatus: String) {
        guard let status = OrderStatus(apiValue: apiStatus),
              let index = orders.firstIndex(where: { $0.id == id }) else { return }
        orders[index].status = status
    }

    /// WebSocket /v1/orders/:id/live: recebe {order_id, status, at} a cada mudança.
    private func connectLive(_ order: Order, client: APIClient) {
        guard let remoteID = order.remoteID, liveTasks[order.id] == nil else { return }
        let task = APIClient.session.webSocketTask(with: client.webSocketRequest("v1/orders/\(remoteID)/live"))
        liveTasks[order.id] = task
        task.resume()
        let id = order.id
        Task { [weak self] in
            while true {
                guard let message = try? await task.receive() else { break }
                let data: Data?
                switch message {
                case .string(let text): data = text.data(using: .utf8)
                case .data(let d): data = d
                @unknown default: data = nil
                }
                guard let self else { break }
                if let data, let live = try? APIClient.decoder.decode(LiveStatusMessage.self, from: data) {
                    self.update(id, apiStatus: live.status)
                    if self.order(id: id)?.status.isFinished == true { break }
                }
            }
            task.cancel(with: .normalClosure, reason: nil)
            self?.liveTasks[id] = nil
        }
    }

    // MARK: Prazo e confiança

    /// Cotação do checkout (POST /v1/orders/quote): taxa, veículo, "chega até" e problemas.
    func quote(items: [CartItem], addressID: String, storeID: String, client: APIClient) async throws -> APIQuote {
        let body = QuoteBody(storeId: storeID, addressId: addressID,
                             items: items.map { .init(productId: $0.product.id, qty: $0.quantity) })
        let response: QuoteResponse = try await client.send("POST", "v1/orders/quote", body: body)
        return response.quote
    }

    /// Avaliação de 1 toque. No modo offline fica só no aparelho.
    func rate(_ id: UUID, rating: Int, client: APIClient?) async throws {
        guard let index = orders.firstIndex(where: { $0.id == id }) else { return }
        if let remoteID = orders[index].remoteID {
            guard let client else { throw APIError.network }
            _ = try await client.send("POST", "v1/orders/\(remoteID)/review",
                                      body: ReviewBody(rating: rating, comment: nil), as: APIClient.Empty.self)
        }
        if let index = orders.firstIndex(where: { $0.id == id }) { orders[index].rating = rating }
    }

    /// "Reportar problema". A foto fica para quando o R2 estiver ligado no servidor.
    func reportIssue(_ id: UUID, kind: IssueKind, productID: String?, description: String, client: APIClient?) async throws {
        guard let index = orders.firstIndex(where: { $0.id == id }) else { return }
        if let remoteID = orders[index].remoteID {
            guard let client else { throw APIError.network }
            let body = IssueBody(kind: kind.rawValue, productId: productID,
                                 description: description.isEmpty ? nil : description)
            let _: IDResponse = try await client.send("POST", "v1/orders/\(remoteID)/issues", body: body)
        }
        if let index = orders.firstIndex(where: { $0.id == id }) {
            orders[index].reportedIssues = (orders[index].reportedIssues ?? []) + [kind]
        }
    }
}
