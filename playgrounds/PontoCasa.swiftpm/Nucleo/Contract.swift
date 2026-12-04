import Foundation

/// Dias da semana com os mesmos números do `Calendar` (domingo = 1).
public enum Weekday: Int, Codable, CaseIterable, Comparable, Identifiable, Sendable {
    case domingo = 1, segunda, terca, quarta, quinta, sexta, sabado

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .domingo: return "Domingo"
        case .segunda: return "Segunda-feira"
        case .terca: return "Terça-feira"
        case .quarta: return "Quarta-feira"
        case .quinta: return "Quinta-feira"
        case .sexta: return "Sexta-feira"
        case .sabado: return "Sábado"
        }
    }

    public var shortName: String {
        switch self {
        case .domingo: return "Dom"
        case .segunda: return "Seg"
        case .terca: return "Ter"
        case .quarta: return "Qua"
        case .quinta: return "Qui"
        case .sexta: return "Sex"
        case .sabado: return "Sáb"
        }
    }

    /// Ordem brasileira habitual, começando na segunda-feira.
    public static var mondayFirst: [Weekday] {
        [.segunda, .terca, .quarta, .quinta, .sexta, .sabado, .domingo]
    }

    public static func < (lhs: Weekday, rhs: Weekday) -> Bool {
        mondayFirst.firstIndex(of: lhs)! < mondayFirst.firstIndex(of: rhs)!
    }
}

/// Termos da jornada contratual (uma versão, com data de vigência).
public struct ContractTerms: Equatable, Sendable {
    public var workdays: Set<Weekday>
    /// Minutos desde a meia-noite.
    public var startMinute: Int
    public var endMinute: Int
    public var breakStartMinute: Int
    public var breakDurationMinutes: Int
    public var restDay: Weekday
    public var hasCompensationAgreement: Bool
    public var hasHourBankAgreement: Bool
    public var hasBreakReductionAgreement: Bool

    public init(
        workdays: Set<Weekday>,
        startMinute: Int,
        endMinute: Int,
        breakStartMinute: Int,
        breakDurationMinutes: Int,
        restDay: Weekday,
        hasCompensationAgreement: Bool = false,
        hasHourBankAgreement: Bool = false,
        hasBreakReductionAgreement: Bool = false
    ) {
        self.workdays = workdays
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.breakStartMinute = breakStartMinute
        self.breakDurationMinutes = breakDurationMinutes
        self.restDay = restDay
        self.hasCompensationAgreement = hasCompensationAgreement
        self.hasHourBankAgreement = hasHourBankAgreement
        self.hasBreakReductionAgreement = hasBreakReductionAgreement
    }

    /// Duração entre entrada e saída, aceitando jornada que passa da meia-noite.
    public var spanMinutes: Int {
        let diff = endMinute - startMinute
        return diff > 0 ? diff : diff + 24 * 60
    }

    public var dailyMinutes: Int {
        max(0, spanMinutes - breakDurationMinutes)
    }

    public var weeklyMinutes: Int {
        dailyMinutes * workdays.count
    }

    /// Avisos de configuração. Não impedem o salvamento: a decisão final
    /// cabe ao empregador, de preferência com a contabilidade.
    public var warnings: [String] {
        var result: [String] = []
        if workdays.isEmpty {
            result.append("Nenhum dia de trabalho selecionado.")
        }
        if workdays.contains(restDay) {
            result.append("O dia de descanso semanal também está marcado como dia de trabalho.")
        }
        if workdays.count == 7 {
            result.append("Todos os dias marcados como trabalho: é obrigatório o descanso semanal remunerado.")
        }
        if dailyMinutes > 8 * 60 && !hasCompensationAgreement {
            result.append("Jornada diária acima de 8 horas sem acordo de compensação.")
        }
        if weeklyMinutes > 44 * 60 && !hasCompensationAgreement {
            result.append("Jornada semanal acima de 44 horas sem acordo de compensação.")
        }
        if spanMinutes > 6 * 60 {
            if breakDurationMinutes < 30 {
                result.append("Intervalo abaixo de 30 minutos.")
            } else if breakDurationMinutes < 60 && !hasBreakReductionAgreement {
                result.append("Intervalo abaixo de 1 hora exige acordo escrito de redução (mínimo de 30 minutos).")
            }
        }
        if breakDurationMinutes > 120 {
            result.append("Intervalo acima de 2 horas.")
        }
        if breakDurationMinutes > 0 && !breakIsInsideJourney {
            result.append("O intervalo previsto fica fora do horário de trabalho.")
        }
        return result
    }

    var breakIsInsideJourney: Bool {
        let relativeStart = (breakStartMinute - startMinute + 24 * 60) % (24 * 60)
        return relativeStart + breakDurationMinutes <= spanMinutes
    }
}

public enum TimeText {
    /// 450 -> "07:30"
    public static func hhmm(minuteOfDay: Int) -> String {
        let m = ((minuteOfDay % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    /// 525 -> "8h45"
    public static func duration(minutes: Int) -> String {
        let sign = minutes < 0 ? "-" : ""
        let m = abs(minutes)
        let h = m / 60, r = m % 60
        return r == 0 ? "\(sign)\(h)h" : "\(sign)\(h)h\(String(format: "%02d", r))"
    }
}
