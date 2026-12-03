import Foundation
import Network
import Observation
import UIKit
import PontoCasaCore

/// Acompanha o tipo de conexão do aparelho. Não lê o nome da rede Wi-Fi:
/// isso exige permissões que a conta gratuita da Apple pode não oferecer
/// (ver docs/LIMITACOES.md). Serve apenas como dado complementar.
@MainActor
@Observable
final class NetworkMonitor {
    private(set) var status: NetworkStatus = .desconhecido
    @ObservationIgnored private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let newStatus: NetworkStatus
            if path.status != .satisfied {
                newStatus = .offline
            } else if path.usesInterfaceType(.wifi) {
                newStatus = .wifi
            } else if path.usesInterfaceType(.wiredEthernet) {
                newStatus = .cabo
            } else if path.usesInterfaceType(.cellular) {
                newStatus = .celular
            } else {
                newStatus = .outra
            }
            Task { @MainActor in
                self?.status = newStatus
            }
        }
        monitor.start(queue: DispatchQueue(label: "PontoCasa.network"))
    }
}

/// Vigia alterações do relógio e do fuso do aparelho e compara a hora do
/// aparelho com a hora informada por um servidor na internet.
/// Nunca altera o horário registrado: apenas gera alertas e indicadores.
@MainActor
@Observable
final class ClockMonitor {
    /// Diferença do aparelho em relação à internet (positivo = adiantado), se conhecida.
    private(set) var internetOffset: TimeInterval?
    private(set) var lastInternetCheck: Date?
    /// Alteração de relógio detectada desde que o app foi aberto.
    private(set) var clockChangeDetected = false
    private(set) var lastAlertMessage: String?

    /// Chamado quando algo deve ir para o histórico de auditoria.
    @ObservationIgnored var onAlert: ((String) -> Void)?

    @ObservationIgnored private var reference = ClockMonitor.makeReference()
    @ObservationIgnored private var timeZoneID = TimeZone.current.identifier
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var timer: Timer?

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.checkDrift(reason: "mudança significativa de horário") }
        })
        observers.append(center.addObserver(
            forName: .NSSystemClockDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.checkDrift(reason: "alteração do relógio do sistema") }
        })
        observers.append(center.addObserver(
            forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.timeZoneChanged() }
        })
        timer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.checkInternetTime() }
        }
        Task { await checkInternetTime() }
    }

    /// Relógio monotônico do sistema, que conta inclusive com o aparelho em repouso
    /// e não muda quando alguém ajusta a data e a hora.
    nonisolated static func monotonicSeconds() -> TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000
    }

    nonisolated static func makeReference() -> ClockReference {
        ClockReference(wallClock: Date(), monotonicSeconds: monotonicSeconds())
    }

    /// Indicadores de relógio a gravar junto com uma nova marcação.
    func flagsForNewPunch() -> [PunchFlag] {
        checkDrift(reason: "conferência na marcação")
        var flags: [PunchFlag] = []
        if clockChangeDetected { flags.append(.alteracaoDeRelogioDetectada) }
        if ClockIntegrity.isSignificant(internetOffset) { flags.append(.relogioDivergenteDaInternet) }
        return flags
    }

    /// Chamado pelo administrador depois de conferir e corrigir o relógio.
    func acknowledge() {
        clockChangeDetected = false
        lastAlertMessage = nil
        reference = ClockMonitor.makeReference()
        Task { await checkInternetTime() }
    }

    private func checkDrift(reason: String) {
        let now = Date()
        let mono = ClockMonitor.monotonicSeconds()
        let drift = ClockIntegrity.drift(since: reference, wallClock: now, monotonicSeconds: mono)
        if ClockIntegrity.isSignificant(drift), let drift {
            clockChangeDetected = true
            let message = "Relógio do aparelho alterado (\(reason)): \(ClockIntegrity.describe(drift))."
            lastAlertMessage = message
            onAlert?(message)
            reference = ClockReference(wallClock: now, monotonicSeconds: mono)
        }
    }

    private func timeZoneChanged() {
        let newID = TimeZone.current.identifier
        guard newID != timeZoneID else { return }
        let message = "Fuso horário alterado de \(timeZoneID) para \(newID)."
        timeZoneID = newID
        lastAlertMessage = message
        onAlert?(message)
    }

    /// Lê o cabeçalho "Date" de um servidor confiável. Falhas são ignoradas:
    /// sem internet o registro continua funcionando normalmente.
    func checkInternetTime() async {
        guard let url = URL(string: "https://www.apple.com") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 10
        let sent = Date()
        guard
            let result = try? await URLSession.shared.data(for: request),
            let http = result.1 as? HTTPURLResponse,
            let header = http.value(forHTTPHeaderField: "Date"),
            let serverDate = ClockIntegrity.parseHTTPDate(header)
        else { return }
        let received = Date()
        let deviceMidpoint = sent.addingTimeInterval(received.timeIntervalSince(sent) / 2)
        let offset = ClockIntegrity.offset(device: deviceMidpoint, reference: serverDate)
        let wasSignificant = ClockIntegrity.isSignificant(internetOffset)
        internetOffset = offset
        lastInternetCheck = received
        if ClockIntegrity.isSignificant(offset) && !wasSignificant {
            let message = "Relógio do aparelho difere da hora da internet: \(ClockIntegrity.describe(offset))."
            lastAlertMessage = message
            onAlert?(message)
        }
    }
}

enum DeviceInfo {
    @MainActor
    static var identifier: String {
        UIDevice.current.identifierForVendor?.uuidString ?? "desconhecido"
    }

    @MainActor
    static var description: String {
        "\(UIDevice.current.model) · iOS \(UIDevice.current.systemVersion)"
    }
}
