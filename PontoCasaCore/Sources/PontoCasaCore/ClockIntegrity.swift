import Foundation

/// Par de referência entre o relógio do aparelho (ajustável pelo usuário)
/// e um relógio monotônico (que o usuário não consegue alterar).
public struct ClockReference: Codable, Equatable, Sendable {
    public var wallClock: Date
    public var monotonicSeconds: TimeInterval

    public init(wallClock: Date, monotonicSeconds: TimeInterval) {
        self.wallClock = wallClock
        self.monotonicSeconds = monotonicSeconds
    }
}

public enum ClockIntegrity {
    /// Diferença tolerada antes de gerar alerta.
    public static let tolerance: TimeInterval = 120

    /// Quanto o relógio do aparelho "andou" a mais (ou a menos) do que o tempo
    /// real decorrido. Devolve nil se o aparelho foi reiniciado (o relógio
    /// monotônico recomeçou), pois aí não há como comparar.
    public static func drift(
        since reference: ClockReference,
        wallClock: Date,
        monotonicSeconds: TimeInterval
    ) -> TimeInterval? {
        guard monotonicSeconds >= reference.monotonicSeconds else { return nil }
        let wallElapsed = wallClock.timeIntervalSince(reference.wallClock)
        let realElapsed = monotonicSeconds - reference.monotonicSeconds
        return wallElapsed - realElapsed
    }

    public static func isSignificant(_ seconds: TimeInterval?) -> Bool {
        guard let seconds else { return false }
        return abs(seconds) > tolerance
    }

    /// Diferença entre o relógio do aparelho e uma hora de referência da internet.
    /// Positivo: aparelho adiantado.
    public static func offset(device: Date, reference: Date) -> TimeInterval {
        device.timeIntervalSince(reference)
    }

    /// Lê o cabeçalho HTTP "Date" (RFC 7231), por exemplo
    /// "Wed, 03 Dec 2026 03:50:30 GMT".
    public static func parseHTTPDate(_ value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: value)
    }

    /// Texto amigável para uma diferença em segundos.
    public static func describe(_ seconds: TimeInterval) -> String {
        let total = Int(abs(seconds).rounded())
        let direction = seconds >= 0 ? "adiantado" : "atrasado"
        if total < 60 { return "\(total) s \(direction)" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) min \(direction)" }
        return "\(minutes / 60) h \(minutes % 60) min \(direction)"
    }
}
