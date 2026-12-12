import SwiftUI

/// "Minha loja": pedidos recebidos pela loja da conta de lojista, com a próxima ação de cada um.
/// Atualiza sozinha a cada 15 segundos enquanto está aberta.
struct MerchantOrdersView: View {
    @Environment(BackendStore.self) private var backend
    @State private var orders: [MerchantOrder] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var storeMessage: String?
    @State private var busyOrderID: String?

    private var openOrders: [MerchantOrder] { orders.filter(\.isOpen) }
    private var finishedOrders: [MerchantOrder] { orders.filter { !$0.isOpen } }

    var body: some View {
        List {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.inter(.subheadline))
                    .foregroundStyle(.secondary)
            }

            Section {
                if openOrders.isEmpty && !isLoading {
                    Text("Nenhum pedido em andamento.")
                        .foregroundStyle(.secondary)
                }
                ForEach(openOrders) { order in
                    MerchantOrderRow(order: order, isBusy: busyOrderID == order.id) { stage in
                        await advance(order, to: stage)
                    }
                }
            } header: {
                Text("Em andamento")
            }

            if !finishedOrders.isEmpty {
                Section("Finalizados") {
                    ForEach(finishedOrders) { order in
                        MerchantOrderRow(order: order, isBusy: false) { _ in }
                    }
                }
            }

            Section {
                Button("Abrir a loja") { Task { await setStore(open: true) } }
                Button("Fechar a loja", role: .destructive) { Task { await setStore(open: false) } }
                if let storeMessage {
                    Text(storeMessage).font(.inter(.footnote)).foregroundStyle(.secondary)
                }
            } header: {
                Text("Loja")
            } footer: {
                Text("Com a loja fechada, os clientes não conseguem fazer pedidos.")
            }
        }
        .navigationTitle("Minha loja")
        .navigationDestination(for: MerchantOrder.self) { order in
            MerchantOrderDetailView(orderID: order.id) { await load() }
        }
        .overlay { if isLoading && orders.isEmpty { ProgressView() } }
        .refreshable { await load() }
        .task {
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            orders = try await backend.merchantOrders()
            errorMessage = nil
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
        }
    }

    private func advance(_ order: MerchantOrder, to stage: MerchantStage) async {
        busyOrderID = order.id
        defer { busyOrderID = nil }
        do {
            try await backend.merchantSetStatus(orderID: order.id, to: stage)
            errorMessage = nil
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
        }
        await load()
    }

    private func setStore(open: Bool) async {
        do {
            try await backend.merchantSetStoreOpen(open)
            storeMessage = open ? "Loja aberta." : "Loja fechada."
        } catch {
            storeMessage = (error as? LocalizedError)?.errorDescription
        }
    }
}

private struct MerchantOrderRow: View {
    let order: MerchantOrder
    let isBusy: Bool
    let advance: (MerchantStage) async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            NavigationLink(value: order) {
                HStack(spacing: Spacing.md) {
                    Image(systemName: order.stage.symbol)
                        .font(.title3)
                        .foregroundStyle(order.isOpen ? Color.brand : Color.secondary)
                        .frame(width: 32)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Pedido \(order.shortID)")
                            .font(.inter(.headline, .semibold))
                        Text(order.stage.title)
                            .font(.inter(.subheadline))
                            .foregroundStyle(order.isOpen ? Color.brandText : Color.secondary)
                        Text(subtitle)
                            .font(.inter(.footnote))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let next = order.stage.next {
                Button {
                    Task { await advance(next.stage) }
                } label: {
                    Group {
                        if isBusy { ProgressView() } else { Text(next.label) }
                    }
                    .frame(maxWidth: .infinity)
                }
                .brandProminentButton()
                .disabled(isBusy)
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    private var subtitle: String {
        var parts = [Money.format(cents: order.totalCents)]
        if let method = PaymentMethod(apiValue: order.paymentMethod) { parts.append(method.title) }
        if let date = order.createdDate { parts.append(date.formatted(date: .omitted, time: .shortened)) }
        return parts.joined(separator: " · ")
    }
}
