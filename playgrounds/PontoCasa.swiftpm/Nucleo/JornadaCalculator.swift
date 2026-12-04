import Foundation

// MARK: - Entradas do cálculo

/// Uma marcação usada no cálculo (original ou, no futuro, ajustada).
public struct PunchEvent: Equatable, Sendable {
    public var type: PunchType
    public var date: Date
    public var isAdjusted: Bool

    public init(type: PunchType, date: Date, isAdjusted: Bool = false) {
        self.type = type
        self.date = date
        self.isAdjusted = isAdjusted
    }
}

/// Versão da jornada contratual com início de vigência.
public struct ContractPeriod: Equatable, Sendable {
    public var effectiveFrom: DayKey
    public var terms: ContractTerms

    public init(effectiveFrom: DayKey, terms: ContractTerms) {
        self.effectiveFrom = effectiveFrom
        self.terms = terms
    }
}

/// Ocorrências administrativas registradas pelo empregador para um dia.
public enum OccurrenceKind: String, Codable, CaseIterable, Sendable {
    case ferias
    case folga
    case feriado
    case faltaJustificada
    case faltaInjustificada
    case atestadoMedico
    case licenca
    case afastamento
    case esquecimentoDeMarcacao

    public var label: String {
        switch self {
        case .ferias: return "Férias"
        case .folga: return "Folga"
        case .feriado: return "Feriado"
        case .faltaJustificada: return "Falta justificada"
        case .faltaInjustificada: return "Falta injustificada"
        case .atestadoMedico: return "Atestado médico"
        case .licenca: return "Licença"
        case .afastamento: return "Afastamento"
        case .esquecimentoDeMarcacao: return "Esquecimento de marcação"
        }
    }

    /// Ocorrências que dispensam as horas previstas do dia (não geram débito).
    public var waivesScheduledHours: Bool {
        switch self {
        case .ferias, .folga, .feriado, .faltaJustificada, .atestadoMedico, .licenca, .afastamento:
            return true
        case .faltaInjustificada, .esquecimentoDeMarcacao:
            return false
        }
    }
}

public struct DayOccurrence: Equatable, Sendable {
    public var day: DayKey
    public var kind: OccurrenceKind
    public var note: String

    public init(day: DayKey, kind: OccurrenceKind, note: String = "") {
        self.day = day
        self.kind = kind
        self.note = note
    }
}

/// Parâmetros do cálculo. Os valores padrão seguem a LC 150/2015 e, onde ela é
/// omissa, a CLT (aplicação subsidiária, art. 19). Valide com a contabilidade.
public struct CalculationSettings: Equatable, Sendable {
    /// Variação diária ignorada (CLT art. 58, §1º: até 10 minutos por dia).
    public var dailyToleranceMinutes = 10
    /// Variação ignorada em cada marcação para atrasos e saídas antecipadas (5 minutos).
    public var perMarkToleranceMinutes = 5
    /// Limite semanal (44 horas).
    public var weeklyLimitMinutes = 44 * 60
    /// Horas extras diárias acima das quais há alerta (LC 150, art. 2º: até 2 por dia).
    public var maxDailyOvertimeMinutes = 120
    /// Descanso mínimo entre jornadas (11 horas).
    public var minimumRestBetweenJourneysMinutes = 11 * 60
    /// Período noturno: 22h às 5h.
    public var nightStartMinute = 22 * 60
    public var nightEndMinute = 5 * 60
    /// Jornada a partir da qual o intervalo de 1 hora (ou 30 min com acordo) é exigido.
    public var breakRequiredAboveMinutes = 6 * 60
    /// Primeiras horas extras do mês que, em regime de compensação, são pagas
    /// (descontadas as horas não trabalhadas no mês): LC 150, art. 2º, §5º.
    public var monthlyPaidOvertimeCapMinutes = 40 * 60
    /// Marcações iguais repetidas dentro deste intervalo são tratadas como duplicadas.
    public var duplicateWindowSeconds: TimeInterval = 120
    /// Jornada sem saída é considerada "em andamento" por até este tempo após a última marcação.
    public var ongoingWindowSeconds: TimeInterval = 16 * 3600

    public init() {}
}

// MARK: - Jornadas

public enum JourneyIssue: String, Equatable, Sendable {
    case missingEntry
    case missingExit
    case missingBreakEnd
    case breakEndWithoutStart
    case breakStartWhileNotWorking

    public var label: String {
        switch self {
        case .missingEntry: return "Falta a marcação de entrada"
        case .missingExit: return "Falta a marcação de saída"
        case .missingBreakEnd: return "Falta o fim do intervalo"
        case .breakEndWithoutStart: return "Fim de intervalo sem início"
        case .breakStartWhileNotWorking: return "Início de intervalo fora da jornada"
        }
    }
}

/// Uma jornada: da entrada até a saída (pode passar da meia-noite).
/// Pertence ao dia da primeira marcação.
public struct Journey: Equatable, Sendable {
    public var day: DayKey
    public var events: [PunchEvent]
    public var start: Date?
    public var end: Date?
    public var workIntervals: [DateInterval]
    public var breakIntervals: [DateInterval]
    public var issues: [JourneyIssue]
    public var duplicatesIgnored: Int

    public var workedSeconds: TimeInterval { workIntervals.reduce(0) { $0 + $1.duration } }
    public var breakSeconds: TimeInterval { breakIntervals.reduce(0) { $0 + $1.duration } }
    public var isComplete: Bool { issues.isEmpty }
    public var lastEventDate: Date? { events.last?.date }

    public func isOngoing(now: Date, window: TimeInterval) -> Bool {
        guard issues == [.missingExit] || issues == [.missingExit, .missingBreakEnd] || issues == [.missingBreakEnd, .missingExit],
              let last = lastEventDate else { return false }
        return now.timeIntervalSince(last) <= window && now >= last
    }
}

// MARK: - Resultados

public enum DayStatus: String, Sendable {
    /// Dia ainda não chegou.
    case future
    /// Jornada em andamento.
    case ongoing
    /// Jornada completa.
    case complete
    /// Faltam marcações.
    case incomplete
    /// Dia de trabalho previsto sem nenhuma marcação nem ocorrência (pendência, não é falta).
    case noRecord
    /// Sem expediente previsto e sem trabalho.
    case off
    /// Ocorrência administrativa (férias, folga, atestado...) sem trabalho.
    case occurrence
    /// Falta injustificada registrada pelo empregador.
    case unjustifiedAbsence

    public var label: String {
        switch self {
        case .future: return "Futuro"
        case .ongoing: return "Em andamento"
        case .complete: return "Completa"
        case .incomplete: return "Incompleta"
        case .noRecord: return "Sem registro"
        case .off: return "Sem expediente"
        case .occurrence: return "Ocorrência"
        case .unjustifiedAbsence: return "Falta injustificada"
        }
    }
}

public enum DayIssue: Equatable, Sendable {
    case journey(JourneyIssue)
    case possibleDuplicate(count: Int)
    case shortBreak(missingMinutes: Int)
    case longBreak(minutes: Int)
    case shortRestBetweenJourneys(restMinutes: Int)
    case tooMuchOvertime(minutes: Int)
    case workedOnRestDay
    case workedOnHoliday(String)
    case noContract

    public var label: String {
        switch self {
        case .journey(let issue): return issue.label
        case .possibleDuplicate(let n): return n == 1 ? "1 marcação duplicada desconsiderada" : "\(n) marcações duplicadas desconsideradas"
        case .shortBreak(let m): return "Intervalo \(m) min menor que o mínimo"
        case .longBreak(let m): return "Intervalo de \(TimeText.duration(minutes: m)), acima de 2 horas"
        case .shortRestBetweenJourneys(let m): return "Descanso entre jornadas de \(TimeText.duration(minutes: m)), abaixo de 11 horas"
        case .tooMuchOvertime(let m): return "\(TimeText.duration(minutes: m)) excedentes no dia, acima do limite de 2 horas"
        case .workedOnRestDay: return "Trabalho no dia de descanso semanal"
        case .workedOnHoliday(let name): return "Trabalho no feriado (\(name))"
        case .noContract: return "Sem jornada contratual vigente nesta data"
        }
    }
}

public struct DaySummary: Equatable, Sendable {
    public var day: DayKey
    public var weekday: Weekday
    public var status: DayStatus
    public var journeys: [Journey]
    public var holiday: Holiday?
    public var occurrence: DayOccurrence?
    public var isScheduledWorkday: Bool
    public var isRestDay: Bool

    /// Horas previstas pelo contrato (antes das ocorrências).
    public var scheduledMinutes: Int
    /// Horas previstas depois de feriados e ocorrências que dispensam o trabalho.
    public var expectedMinutes: Int
    /// Tempo de relógio efetivamente trabalhado.
    public var workedMinutes: Int
    public var breakMinutes: Int
    /// Minutos de relógio entre 22h e 5h.
    public var nightMinutes: Int
    /// Acréscimo da hora noturna reduzida (52min30s): 1/7 dos minutos noturnos.
    public var nightReductionMinutes: Int
    /// Trabalhado + acréscimo da hora noturna.
    public var creditedMinutes: Int
    /// Horas acima do previsto no dia (fora de feriado e descanso semanal).
    public var excessMinutes: Int
    /// Horas abaixo do previsto num dia trabalhado.
    public var deficitMinutes: Int
    public var lateMinutes: Int
    public var earlyLeaveMinutes: Int
    /// Horas trabalhadas em feriado ou no dia de descanso semanal.
    public var restOrHolidayMinutes: Int
    /// Horas previstas não trabalhadas por falta injustificada.
    public var unjustifiedAbsenceMinutes: Int
    /// Parte do intervalo mínimo não usufruída.
    public var suppressedBreakMinutes: Int
    public var issues: [DayIssue]

    public var firstEntry: Date? { journeys.compactMap(\.start).min() }
    public var lastExit: Date? { journeys.compactMap(\.end).max() }
    public var hasAdjustedPunches: Bool { journeys.contains { $0.events.contains(where: \.isAdjusted) } }
}

public struct WeekSummary: Equatable, Sendable {
    public var firstDay: DayKey
    public var lastDay: DayKey
    /// Horas creditadas em dias normais (exclui feriados e descanso semanal).
    public var regularCreditedMinutes: Int
    public var dailyExcessMinutes: Int
    /// Horas acima de 44 na semana que ainda não foram contadas como excedente diário.
    public var weeklyExtraMinutes: Int
}

public struct MonthSummary: Equatable, Sendable {
    public var year: Int
    public var month: Int
    public var days: [DaySummary]
    /// Semanas (segunda a domingo) que terminam neste mês.
    public var weeks: [WeekSummary]

    public var scheduledMinutes: Int
    public var expectedMinutes: Int
    public var workedMinutes: Int
    public var creditedMinutes: Int
    public var nightMinutes: Int
    public var nightReductionMinutes: Int
    public var dailyExcessMinutes: Int
    public var weeklyExtraMinutes: Int
    /// Excedentes registrados (diários + semanais), antes de qualquer compensação.
    public var registeredExcessMinutes: Int
    public var deficitMinutes: Int
    public var lateMinutes: Int
    public var earlyLeaveMinutes: Int
    public var restOrHolidayMinutes: Int
    public var holidaysWorked: Int
    public var unjustifiedAbsenceDays: Int
    public var unjustifiedAbsenceMinutes: Int
    public var justifiedAbsenceDays: Int
    public var occurrenceCounts: [OccurrenceKind: Int]
    public var suppressedBreakMinutes: Int
    public var pendingDays: Int
    public var incompleteDays: Int

    public var hasCompensationRegime: Bool
    /// Horas não trabalhadas descontadas das extras (só em regime de compensação).
    public var compensatedMinutes: Int
    /// Estimativa de horas extras a pagar no mês (adicional mínimo de 50%).
    public var overtimeDueMinutes: Int
    /// Saldo que vai para o banco de horas (compensável em até 1 ano).
    public var hourBankMinutes: Int
}

// MARK: - Cálculo

public enum JornadaCalculator {

    /// Agrupa marcações em jornadas. Nunca inventa horários: períodos sem as
    /// marcações necessárias simplesmente não são contados e geram pendências.
    public static func journeys(
        from events: [PunchEvent],
        calendar: Calendar,
        settings: CalculationSettings = CalculationSettings()
    ) -> [Journey] {
        let sorted = events.sorted { $0.date < $1.date }

        // Remove repetições imediatas (mesmo tipo em poucos segundos).
        var cleaned: [PunchEvent] = []
        var duplicateDates: [Date] = []
        for event in sorted {
            if let previous = cleaned.last,
               previous.type == event.type,
               event.date.timeIntervalSince(previous.date) <= settings.duplicateWindowSeconds {
                duplicateDates.append(event.date)
                continue
            }
            cleaned.append(event)
        }

        var groups: [[PunchEvent]] = []
        var current: [PunchEvent] = []
        for event in cleaned {
            if event.type == .entrada, !current.isEmpty {
                groups.append(current)
                current = []
            }
            current.append(event)
            if event.type == .saida {
                groups.append(current)
                current = []
            }
        }
        if !current.isEmpty { groups.append(current) }

        var journeys = groups.map { build($0, calendar: calendar) }
        for date in duplicateDates {
            if let index = journeys.lastIndex(where: { ($0.events.first?.date ?? .distantFuture) <= date }) {
                journeys[index].duplicatesIgnored += 1
            }
        }
        return journeys
    }

    private enum State { case off, working, onBreak }

    private static func build(_ events: [PunchEvent], calendar: Calendar) -> Journey {
        var state = State.off
        var work: [DateInterval] = []
        var breaks: [DateInterval] = []
        var issues: [JourneyIssue] = []
        var previousDate: Date?

        if events.first?.type != .entrada {
            issues.append(.missingEntry)
        }

        for event in events {
            if let previousDate, event.date > previousDate {
                let interval = DateInterval(start: previousDate, end: event.date)
                switch state {
                case .working: work.append(interval)
                case .onBreak: breaks.append(interval)
                case .off: break
                }
            }
            switch event.type {
            case .entrada:
                state = .working
            case .inicioIntervalo:
                if state != .working { issues.append(.breakStartWhileNotWorking) }
                state = .onBreak
            case .fimIntervalo:
                if state != .onBreak { issues.append(.breakEndWithoutStart) }
                state = .working
            case .saida:
                if state == .onBreak { issues.append(.missingBreakEnd) }
                state = .off
            }
            previousDate = event.date
        }

        switch state {
        case .off: break
        case .working: issues.append(.missingExit)
        case .onBreak:
            issues.append(.missingBreakEnd)
            issues.append(.missingExit)
        }

        let first = events.first?.date ?? Date(timeIntervalSince1970: 0)
        return Journey(
            day: DayKey(first, calendar: calendar),
            events: events,
            start: events.first(where: { $0.type == .entrada })?.date,
            end: events.last(where: { $0.type == .saida })?.date,
            workIntervals: work,
            breakIntervals: breaks,
            issues: issues,
            duplicatesIgnored: 0
        )
    }

    /// Minutos de relógio de um intervalo que caem entre 22h e 5h.
    public static func nightSeconds(
        in interval: DateInterval,
        calendar: Calendar,
        settings: CalculationSettings = CalculationSettings()
    ) -> TimeInterval {
        var total: TimeInterval = 0
        var day = DayKey(interval.start, calendar: calendar).adding(days: -1, calendar: calendar)
        let lastDay = DayKey(interval.end, calendar: calendar)
        while day <= lastDay {
            let windowStart = day.date(atMinute: settings.nightStartMinute, in: calendar)
            let windowEnd = day.date(atMinute: 1440 + settings.nightEndMinute, in: calendar)
            let window = DateInterval(start: windowStart, end: windowEnd)
            if let overlap = window.intersection(with: interval) {
                total += overlap.duration
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return total
    }

    static func contract(on day: DayKey, in contracts: [ContractPeriod]) -> ContractTerms? {
        contracts
            .filter { $0.effectiveFrom <= day }
            .max { $0.effectiveFrom < $1.effectiveFrom }?
            .terms
    }

    static func minutes(_ seconds: TimeInterval) -> Int {
        Int((seconds / 60).rounded())
    }

    /// Resumo de cada dia num intervalo de datas (inclusive).
    public static func days(
        from firstDay: DayKey,
        through lastDay: DayKey,
        punches: [PunchEvent],
        contracts: [ContractPeriod],
        occurrences: [DayOccurrence] = [],
        holidays: [Holiday] = [],
        settings: CalculationSettings = CalculationSettings(),
        calendar: Calendar,
        now: Date = Date()
    ) -> [DaySummary] {
        let allJourneys = journeys(from: punches, calendar: calendar, settings: settings)
        let journeysByDay = Dictionary(grouping: allJourneys, by: \.day)
        let occurrenceByDay = Dictionary(occurrences.map { ($0.day, $0) }, uniquingKeysWith: { _, last in last })
        var holidayByDay: [DayKey: Holiday] = [:]
        for holiday in holidays where holidayByDay[holiday.day] == nil {
            holidayByDay[holiday.day] = holiday
        }

        // Descanso entre jornadas: fim da jornada anterior até o início da seguinte.
        var restBefore: [DayKey: Int] = [:]
        var previousEnd: Date?
        for journey in allJourneys {
            if let start = journey.start, let previousEnd, start > previousEnd {
                let rest = minutes(start.timeIntervalSince(previousEnd))
                restBefore[journey.day] = min(restBefore[journey.day] ?? .max, rest)
            }
            if let end = journey.end { previousEnd = end }
        }

        let today = DayKey(now, calendar: calendar)
        var result: [DaySummary] = []
        var day = firstDay
        while day <= lastDay {
            result.append(summarize(
                day: day,
                journeys: journeysByDay[day] ?? [],
                terms: contract(on: day, in: contracts),
                occurrence: occurrenceByDay[day],
                holiday: holidayByDay[day],
                restBefore: restBefore[day],
                today: today,
                now: now,
                settings: settings,
                calendar: calendar
            ))
            day = day.adding(days: 1, calendar: calendar)
        }
        return result
    }

    private static func summarize(
        day: DayKey,
        journeys: [Journey],
        terms: ContractTerms?,
        occurrence: DayOccurrence?,
        holiday: Holiday?,
        restBefore: Int?,
        today: DayKey,
        now: Date,
        settings: CalculationSettings,
        calendar: Calendar
    ) -> DaySummary {
        let weekday = day.weekday(in: calendar)
        let isWorkday = terms?.workdays.contains(weekday) ?? false
        let isRestDay = terms?.restDay == weekday
        // Horas previstas, já com o acréscimo da hora noturna reduzida do horário contratual.
        let scheduled = isWorkday ? (terms.map { scheduledCreditedMinutes($0, day: day, settings: settings, calendar: calendar) } ?? 0) : 0

        var expected = scheduled
        if holiday != nil { expected = 0 }
        if let occurrence, occurrence.kind.waivesScheduledHours { expected = 0 }

        let workIntervals = journeys.flatMap(\.workIntervals)
        let workedSeconds = workIntervals.reduce(0) { $0 + $1.duration }
        let nightSecs = workIntervals.reduce(0) { $0 + nightSeconds(in: $1, calendar: calendar, settings: settings) }
        let worked = minutes(workedSeconds)
        let night = minutes(nightSecs)
        let nightReduction = minutes(nightSecs / 7)
        let credited = worked + nightReduction
        let breakTotal = minutes(journeys.reduce(0) { $0 + $1.breakSeconds })

        let ongoing = journeys.contains { $0.isOngoing(now: now, window: settings.ongoingWindowSeconds) }
        let incomplete = journeys.contains { !$0.isComplete && !$0.isOngoing(now: now, window: settings.ongoingWindowSeconds) }

        var issues: [DayIssue] = []
        if terms == nil { issues.append(.noContract) }
        for journey in journeys {
            if journey.isOngoing(now: now, window: settings.ongoingWindowSeconds) { continue }
            for issue in journey.issues where !issues.contains(.journey(issue)) {
                issues.append(.journey(issue))
            }
        }
        let duplicates = journeys.reduce(0) { $0 + $1.duplicatesIgnored }
        if duplicates > 0 { issues.append(.possibleDuplicate(count: duplicates)) }

        var excess = 0, deficit = 0, late = 0, early = 0, special = 0, unjustified = 0, suppressed = 0

        let isSpecial = holiday != nil || isRestDay
        if isSpecial {
            special = credited
            if credited > 0 {
                if let holiday { issues.append(.workedOnHoliday(holiday.name)) } else { issues.append(.workedOnRestDay) }
            }
        } else if journeys.isEmpty {
            if occurrence?.kind == .faltaInjustificada {
                unjustified = expected
            }
        } else {
            let diff = credited - expected
            if diff > 0 {
                // Mesmo com marcações faltando, horas já trabalhadas acima do previsto contam.
                excess = diff > settings.dailyToleranceMinutes ? diff : 0
            } else if !incomplete && !ongoing {
                deficit = -diff > settings.dailyToleranceMinutes ? -diff : 0
                if occurrence?.kind == .faltaInjustificada {
                    unjustified = deficit
                    deficit = 0
                }
            }
        }

        // Atrasos e saídas antecipadas em relação ao horário contratual.
        if expected > 0, let terms {
            if let entry = journeys.compactMap(\.start).min() {
                let plannedStart = day.date(atMinute: terms.startMinute, in: calendar)
                let lateMinutes = minutes(entry.timeIntervalSince(plannedStart))
                if lateMinutes > settings.perMarkToleranceMinutes { late = lateMinutes }
            }
            if !ongoing, let exit = journeys.compactMap(\.end).max() {
                let endMinute = terms.endMinute > terms.startMinute ? terms.endMinute : terms.endMinute + 1440
                let plannedEnd = day.date(atMinute: endMinute, in: calendar)
                let earlyMinutes = minutes(plannedEnd.timeIntervalSince(exit))
                if earlyMinutes > settings.perMarkToleranceMinutes { early = earlyMinutes }
            }
        }

        // Intervalo mínimo (1 hora, ou 30 minutos com acordo escrito) e máximo (2 horas).
        if !ongoing && worked > settings.breakRequiredAboveMinutes {
            let required = (terms?.hasBreakReductionAgreement ?? false) ? 30 : 60
            if breakTotal < required {
                suppressed = required - breakTotal
                issues.append(.shortBreak(missingMinutes: suppressed))
            }
        }
        if breakTotal > 120 && !(terms?.hasBreakReductionAgreement ?? false) {
            issues.append(.longBreak(minutes: breakTotal))
        }

        if let restBefore, restBefore < settings.minimumRestBetweenJourneysMinutes {
            issues.append(.shortRestBetweenJourneys(restMinutes: restBefore))
        }
        if !isSpecial && excess > settings.maxDailyOvertimeMinutes {
            issues.append(.tooMuchOvertime(minutes: excess))
        }

        let status: DayStatus
        if ongoing {
            status = .ongoing
        } else if incomplete {
            status = .incomplete
        } else if !journeys.isEmpty {
            status = .complete
        } else if day > today {
            status = .future
        } else if occurrence?.kind == .faltaInjustificada {
            status = .unjustifiedAbsence
        } else if let occurrence, occurrence.kind != .esquecimentoDeMarcacao {
            status = .occurrence
        } else if expected > 0 && day < today {
            status = .noRecord
        } else if expected > 0 {
            // Hoje, ainda sem marcações.
            status = .future
        } else {
            status = .off
        }

        return DaySummary(
            day: day,
            weekday: weekday,
            status: status,
            journeys: journeys,
            holiday: holiday,
            occurrence: occurrence,
            isScheduledWorkday: isWorkday,
            isRestDay: isRestDay,
            scheduledMinutes: scheduled,
            expectedMinutes: expected,
            workedMinutes: worked,
            breakMinutes: breakTotal,
            nightMinutes: night,
            nightReductionMinutes: nightReduction,
            creditedMinutes: credited,
            excessMinutes: excess,
            deficitMinutes: deficit,
            lateMinutes: late,
            earlyLeaveMinutes: early,
            restOrHolidayMinutes: special,
            unjustifiedAbsenceMinutes: unjustified,
            suppressedBreakMinutes: suppressed,
            issues: issues
        )
    }

    /// Minutos previstos de um dia de trabalho, somando o acréscimo da hora noturna
    /// reduzida quando o horário contratual entra no período das 22h às 5h.
    public static func scheduledCreditedMinutes(
        _ terms: ContractTerms,
        day: DayKey,
        settings: CalculationSettings = CalculationSettings(),
        calendar: Calendar
    ) -> Int {
        let start = terms.startMinute
        let end = terms.endMinute > start ? terms.endMinute : terms.endMinute + 1440
        var breakStart = terms.breakStartMinute
        if breakStart < start { breakStart += 1440 }
        var segments: [(Int, Int)] = []
        if terms.breakDurationMinutes > 0 && breakStart >= start && breakStart + terms.breakDurationMinutes <= end {
            segments = [(start, breakStart), (breakStart + terms.breakDurationMinutes, end)]
        } else {
            segments = [(start, end)]
        }
        var night: TimeInterval = 0
        for (a, b) in segments where b > a {
            let interval = DateInterval(
                start: day.date(atMinute: a, in: calendar),
                end: day.date(atMinute: b, in: calendar)
            )
            night += nightSeconds(in: interval, calendar: calendar, settings: settings)
        }
        return terms.dailyMinutes + minutes(night / 7)
    }

    /// Divide as horas excedentes do mês entre pagamento e banco de horas.
    /// Sem acordo de compensação, todo excedente é hora extra devida.
    /// Com acordo (LC 150, art. 2º, §5º): das primeiras 40 horas descontam-se as
    /// horas não trabalhadas no mês e o restante é pago; o que passar de 40 horas
    /// vai para o banco de horas, compensável em até 1 ano.
    public static func compensation(
        registeredMinutes: Int,
        deficitMinutes: Int,
        hasRegime: Bool,
        capMinutes: Int = 40 * 60
    ) -> (compensated: Int, due: Int, bank: Int) {
        guard hasRegime else { return (0, registeredMinutes, 0) }
        let firstHours = min(registeredMinutes, capMinutes)
        let compensated = min(firstHours, deficitMinutes)
        return (compensated, firstHours - compensated, registeredMinutes - firstHours)
    }

    /// Semanas de segunda a domingo. As horas acima de 44 na semana entram como
    /// extra apenas na parte que não foi contada como excedente diário (sem duplicidade).
    public static func weeks(
        from days: [DaySummary],
        settings: CalculationSettings = CalculationSettings(),
        calendar: Calendar
    ) -> [WeekSummary] {
        var result: [WeekSummary] = []
        var bucket: [DaySummary] = []
        func close() {
            guard let first = bucket.first, let last = bucket.last else { return }
            let regular = bucket.filter { $0.holiday == nil && !$0.isRestDay }
            let credited = regular.reduce(0) { $0 + $1.creditedMinutes }
            let dailyExcess = regular.reduce(0) { $0 + $1.excessMinutes }
            let weeklyExtra = max(0, credited - dailyExcess - settings.weeklyLimitMinutes)
            result.append(WeekSummary(
                firstDay: first.day,
                lastDay: last.day,
                regularCreditedMinutes: credited,
                dailyExcessMinutes: dailyExcess,
                weeklyExtraMinutes: weeklyExtra
            ))
            bucket = []
        }
        for day in days {
            bucket.append(day)
            if day.weekday == .domingo { close() }
        }
        close()
        return result
    }

    /// Resumo mensal. Calcula também a semana anterior e a seguinte, para que as
    /// semanas que cruzam a virada do mês sejam apuradas por inteiro.
    public static func month(
        year: Int,
        month: Int,
        punches: [PunchEvent],
        contracts: [ContractPeriod],
        occurrences: [DayOccurrence] = [],
        extraHolidays: [Holiday] = [],
        settings: CalculationSettings = CalculationSettings(),
        calendar: Calendar,
        now: Date = Date()
    ) -> MonthSummary {
        let firstOfMonth = DayKey(year: year, month: month, day: 1)
        let lastOfMonth = DayKey(year: year, month: month, day: DayKey.daysInMonth(year: year, month: month, calendar: calendar))

        // Segunda-feira da semana do dia 1 e domingo da semana do último dia.
        var rangeStart = firstOfMonth
        while rangeStart.weekday(in: calendar) != .segunda {
            rangeStart = rangeStart.adding(days: -1, calendar: calendar)
        }
        var rangeEnd = lastOfMonth
        while rangeEnd.weekday(in: calendar) != .domingo {
            rangeEnd = rangeEnd.adding(days: 1, calendar: calendar)
        }

        var holidays = extraHolidays
        for y in Set([rangeStart.year, rangeEnd.year]) {
            holidays += BrazilianHolidays.national(year: y, calendar: calendar)
        }

        let allDays = days(
            from: rangeStart,
            through: rangeEnd,
            punches: punches,
            contracts: contracts,
            occurrences: occurrences,
            holidays: holidays,
            settings: settings,
            calendar: calendar,
            now: now
        )
        let monthDays = allDays.filter { $0.day >= firstOfMonth && $0.day <= lastOfMonth }
        // Cada semana é atribuída ao mês em que termina (domingo).
        let monthWeeks = weeks(from: allDays, settings: settings, calendar: calendar)
            .filter { $0.lastDay >= firstOfMonth && $0.lastDay <= lastOfMonth }

        func sum(_ keyPath: KeyPath<DaySummary, Int>) -> Int {
            monthDays.reduce(0) { $0 + $1[keyPath: keyPath] }
        }

        let dailyExcess = sum(\.excessMinutes)
        let weeklyExtra = monthWeeks.reduce(0) { $0 + $1.weeklyExtraMinutes }
        let registered = dailyExcess + weeklyExtra
        let deficit = sum(\.deficitMinutes)

        var occurrenceCounts: [OccurrenceKind: Int] = [:]
        for day in monthDays {
            if let kind = day.occurrence?.kind { occurrenceCounts[kind, default: 0] += 1 }
        }
        let justifiedKinds: Set<OccurrenceKind> = [.faltaJustificada, .atestadoMedico]

        let termsAtEnd = contract(on: lastOfMonth, in: contracts)
        let regime = (termsAtEnd?.hasCompensationAgreement ?? false) || (termsAtEnd?.hasHourBankAgreement ?? false)

        let split = compensation(
            registeredMinutes: registered,
            deficitMinutes: deficit,
            hasRegime: regime,
            capMinutes: settings.monthlyPaidOvertimeCapMinutes
        )
        let compensated = split.compensated, due = split.due, bank = split.bank

        return MonthSummary(
            year: year,
            month: month,
            days: monthDays,
            weeks: monthWeeks,
            scheduledMinutes: sum(\.scheduledMinutes),
            expectedMinutes: sum(\.expectedMinutes),
            workedMinutes: sum(\.workedMinutes),
            creditedMinutes: sum(\.creditedMinutes),
            nightMinutes: sum(\.nightMinutes),
            nightReductionMinutes: sum(\.nightReductionMinutes),
            dailyExcessMinutes: dailyExcess,
            weeklyExtraMinutes: weeklyExtra,
            registeredExcessMinutes: registered,
            deficitMinutes: deficit,
            lateMinutes: sum(\.lateMinutes),
            earlyLeaveMinutes: sum(\.earlyLeaveMinutes),
            restOrHolidayMinutes: sum(\.restOrHolidayMinutes),
            holidaysWorked: monthDays.filter { $0.holiday != nil && $0.creditedMinutes > 0 }.count,
            unjustifiedAbsenceDays: monthDays.filter { $0.occurrence?.kind == .faltaInjustificada }.count,
            unjustifiedAbsenceMinutes: sum(\.unjustifiedAbsenceMinutes),
            justifiedAbsenceDays: monthDays.filter { day in day.occurrence.map { justifiedKinds.contains($0.kind) } ?? false }.count,
            occurrenceCounts: occurrenceCounts,
            suppressedBreakMinutes: sum(\.suppressedBreakMinutes),
            pendingDays: monthDays.filter { $0.status == .noRecord }.count,
            incompleteDays: monthDays.filter { $0.status == .incomplete }.count,
            hasCompensationRegime: regime,
            compensatedMinutes: compensated,
            overtimeDueMinutes: due,
            hourBankMinutes: bank
        )
    }
}
