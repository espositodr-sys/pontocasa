import SwiftUI
import PontoCasaCore

enum Theme {
    /// Terracota da casa (cor de destaque).
    static let brand = Color("AccentColor")
    // Tons um pouco mais fortes que a paleta, para o texto branco ter bom contraste.
    static let entry = Color(hex: 0x6E8E62)
    static let pause = Casa.butter
    static let back = Color(hex: 0x557A8B)
    static let exit = Color(hex: 0xC9622F)
    static let secondary = Casa.inkSoft

    static func color(for type: PunchType) -> Color {
        switch type {
        case .entrada: return entry
        case .inicioIntervalo: return pause
        case .fimIntervalo: return back
        case .saida: return exit
        }
    }

    /// Cor para ícones e textos sobre fundo claro (o amarelo vira madeira).
    static func accent(for type: PunchType) -> Color {
        type == .inicioIntervalo ? Casa.honey : color(for: type)
    }

    /// Cor do texto sobre o botão (o amarelo pede texto escuro).
    static func textColor(for type: PunchType) -> Color {
        type == .inicioIntervalo ? Casa.ink : .white
    }

    static func icon(for type: PunchType) -> String {
        switch type {
        case .entrada: return "figure.walk.arrival"
        case .inicioIntervalo: return "cup.and.saucer.fill"
        case .fimIntervalo: return "arrow.uturn.backward.circle.fill"
        case .saida: return "figure.walk.departure"
        }
    }

    /// Frase amigável na confirmação da marcação.
    static func friendlyMessage(for type: PunchType) -> String {
        switch type {
        case .entrada: return "Bom trabalho!"
        case .inicioIntervalo: return "Bom intervalo!"
        case .fimIntervalo: return "Bem-vinda de volta!"
        case .saida: return "Tenha um bom descanso!"
        }
    }

    /// "Bom dia", "Boa tarde" ou "Boa noite".
    static func greeting(at date: Date = .now) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5..<12: return "Bom dia"
        case 12..<18: return "Boa tarde"
        default: return "Boa noite"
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
