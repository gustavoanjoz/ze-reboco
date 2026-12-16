import Foundation
import Network
import Observation

/// Estado da internet do aparelho (NWPathMonitor), observável pelas telas.
/// Pensado para o nosso público: muita gente em plano de dados pequeno, 3G/4G fraco e Wi-Fi que cai.
@Observable
@MainActor
final class NetworkMonitor {
    /// Há caminho de rede. Não garante que o servidor responde (isso o APIClient trata com novas tentativas).
    private(set) var isOnline = true
    /// "Modo de Pouco Dados" do iPhone ligado: carregar menos imagens e menos coisas por trás.
    private(set) var isConstrained = false
    /// Rede cara (dados móveis ou hotspot).
    private(set) var isExpensive = false

    /// Muda a cada volta da conexão; telas usam em `.task(id:)` para recarregar o que falhou.
    private(set) var reconnections = 0

    private let monitor = NWPathMonitor()

    init(monitors: Bool = true) {
        guard monitors else { return }
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            let constrained = path.isConstrained
            let expensive = path.isExpensive
            Task { @MainActor [weak self] in self?.update(online: online, constrained: constrained, expensive: expensive) }
        }
        monitor.start(queue: DispatchQueue(label: "zereboco.network-monitor", qos: .utility))
    }

    /// Para prévias e testes.
    static func preview(online: Bool) -> NetworkMonitor {
        let monitor = NetworkMonitor(monitors: false)
        monitor.isOnline = online
        return monitor
    }

    private func update(online: Bool, constrained: Bool, expensive: Bool) {
        if online && !isOnline { reconnections += 1 }
        if online != isOnline { isOnline = online }
        if constrained != isConstrained { isConstrained = constrained }
        if expensive != isExpensive { isExpensive = expensive }
    }
}
