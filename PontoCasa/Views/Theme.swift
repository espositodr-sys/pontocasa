import SwiftUI
import PontoCasaCore

enum Theme {
    /// Azul-petróleo institucional.
    static let brand = Color("AccentColor")
    static let entry = Color.green
    static let pause = Color.blue
    static let exit = Color.red
    static let secondary = Color.gray

    static func color(for type: PunchType) -> Color {
        switch type {
        case .entrada: return entry
        case .inicioIntervalo, .fimIntervalo: return pause
        case .saida: return exit
        }
    }

    static func icon(for type: PunchType) -> String {
        switch type {
        case .entrada: return "arrow.right.circle.fill"
        case .inicioIntervalo: return "cup.and.saucer.fill"
        case .fimIntervalo: return "arrow.uturn.backward.circle.fill"
        case .saida: return "arrow.left.circle.fill"
        }
    }

    static func icon(for status: NetworkStatus) -> String {
        switch status {
        case .wifi: return "wifi"
        case .cabo: return "cable.connector"
        case .celular: return "antenna.radiowaves.left.and.right"
        case .outra: return "network"
        case .offline: return "wifi.slash"
        case .desconhecido: return "questionmark.circle"
        }
    }
}

enum Formatters {
    static let time: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    static let shortTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "HH:mm"
        return f
    }()

    static let longDate: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEEE, d 'de' MMMM 'de' yyyy"
        return f
    }()

    static let dayMonth: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEE, dd/MM/yyyy"
        return f
    }()

    static let dateTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd/MM/yyyy HH:mm:ss"
        return f
    }()

    /// Horário no fuso em que a marcação foi feita.
    static func time(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.timeZone = zone
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}

extension Date {
    /// Minutos desde a meia-noite (para os seletores de horário).
    var minuteOfDay: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: self)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    static func today(atMinute minute: Int) -> Date {
        Calendar.current.date(
            bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now
        ) ?? .now
    }
}
