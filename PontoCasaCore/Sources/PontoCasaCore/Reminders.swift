import Foundation

/// Avisos da tela de ponto (sonoros e visuais) para os horários da jornada
/// contratual. São só lembretes: nunca impedem nem registram marcações.
public enum ReminderKind: String, Sendable {
    /// Perto do início do intervalo previsto.
    case breakStart
    /// Perto do fim da jornada prevista.
    case end
}

public struct Reminder: Equatable, Sendable {
    public var kind: ReminderKind
    /// Horário previsto (início do intervalo ou saída).
    public var scheduled: Date
    /// Minutos que faltam (0 quando o horário já chegou ou passou).
    public var minutesLeft: Int
    /// Identifica o aviso do dia, para tocar o som uma única vez.
    public var id: String

    public init(kind: ReminderKind, scheduled: Date, minutesLeft: Int, id: String) {
        self.kind = kind
        self.scheduled = scheduled
        self.minutesLeft = minutesLeft
        self.id = id
    }

    public var title: String {
        switch kind {
        case .breakStart:
            return "Hora de iniciar seu intervalo"
        case .end:
            if minutesLeft > 0 {
                return "Faltam \(minutesLeft) \(minutesLeft == 1 ? "minuto" : "minutos") para o término da sua jornada"
            }
            return "Sua jornada terminou"
        }
    }

    public func detail(time: String) -> String {
        switch kind {
        case .breakStart:
            return minutesLeft > 0
                ? "Intervalo previsto às \(time) (em \(minutesLeft) min)."
                : "Intervalo previsto às \(time)."
        case .end:
            return minutesLeft > 0 ? "Saída prevista às \(time)." : "Saída prevista às \(time). Não esqueça de registrar a saída."
        }
    }
}

public struct ReminderSettings: Equatable, Sendable {
    /// Minutos de antecedência do aviso de intervalo.
    public var breakLeadMinutes: Int
    /// Minutos de antecedência do aviso de saída.
    public var endLeadMinutes: Int
    /// Por quanto tempo o aviso continua na tela depois do horário previsto.
    public var keepAfterMinutes: Int

    public init(breakLeadMinutes: Int = 5, endLeadMinutes: Int = 10, keepAfterMinutes: Int = 60) {
        self.breakLeadMinutes = breakLeadMinutes
        self.endLeadMinutes = endLeadMinutes
        self.keepAfterMinutes = keepAfterMinutes
    }
}

public enum Reminders {
    /// Aviso ativo agora, se houver.
    /// - Parameters:
    ///   - journey: marcações da jornada em aberto (desde a última saída), em ordem.
    public static func active(
        terms: ContractTerms?,
        journey: [(type: PunchType, date: Date)],
        now: Date,
        settings: ReminderSettings = ReminderSettings(),
        calendar: Calendar
    ) -> Reminder? {
        guard let terms, let first = journey.first, first.type == .entrada else { return nil }
        guard PunchSequence.status(after: journey.map(\.type)) == .trabalhando else { return nil }

        // A jornada pertence ao dia da entrada. Em dia de folga não há avisos.
        let day = DayKey(first.date, calendar: calendar)
        guard terms.workdays.contains(day.weekday(in: calendar)) else { return nil }

        func scheduled(_ minute: Int) -> Date {
            // Horários antes da entrada prevista são do dia seguinte (jornada noturna).
            minute < terms.startMinute
                ? day.adding(days: 1, calendar: calendar).date(atMinute: minute, in: calendar)
                : day.date(atMinute: minute, in: calendar)
        }
        let keep = TimeInterval(settings.keepAfterMinutes * 60)

        func make(_ kind: ReminderKind, at date: Date, lead: Int) -> Reminder? {
            guard now >= date.addingTimeInterval(-TimeInterval(lead * 60)), now < date.addingTimeInterval(keep) else { return nil }
            let left = max(0, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
            return Reminder(kind: kind, scheduled: date, minutesLeft: left, id: "\(kind.rawValue)-\(day)")
        }

        let end = scheduled(terms.endMinute)
        if let reminder = make(.end, at: end, lead: settings.endLeadMinutes) {
            return reminder
        }
        let hadBreak = journey.contains { $0.type == .inicioIntervalo }
        if terms.breakDurationMinutes > 0 && !hadBreak {
            return make(.breakStart, at: scheduled(terms.breakStartMinute), lead: settings.breakLeadMinutes)
        }
        return nil
    }

    /// Minutos que ainda faltam para completar o intervalo contratual, se a
    /// empregada tentar registrar o retorno antes. Nil se o intervalo já foi cumprido.
    public static func breakMinutesLeft(
        terms: ContractTerms?,
        journey: [(type: PunchType, date: Date)],
        now: Date
    ) -> Int? {
        guard let terms, terms.breakDurationMinutes > 0,
              journey.last?.type == .inicioIntervalo, let start = journey.last?.date else { return nil }
        let elapsed = now.timeIntervalSince(start)
        let required = TimeInterval(terms.breakDurationMinutes * 60)
        guard elapsed < required else { return nil }
        return max(1, Int(((required - elapsed) / 60).rounded(.up)))
    }
}
