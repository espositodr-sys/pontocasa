import Foundation

/// Uma linha da folha mensal de ponto.
public struct TimesheetRow: Equatable, Sendable {
    public var day: DayKey
    public var weekday: Weekday
    public var entry: String
    public var breakStart: String
    public var breakEnd: String
    public var exit: String
    public var total: String
    public var excess: String
    public var observations: String
    /// Feriado, descanso, folga ou dia fora da escala (para destacar na folha).
    public var isNonWorkingDay: Bool
    public var hasAdjustment: Bool
}

/// Monta a folha mensal (todas as linhas do mês, inclusive fins de semana e feriados)
/// e a exportação em CSV.
public enum Timesheet {
    public static let adjustmentMark = "*"

    public static func rows(_ summary: MonthSummary, calendar: Calendar) -> [TimesheetRow] {
        summary.days.map { row(for: $0, calendar: calendar) }
    }

    static func time(_ date: Date?, adjusted: Bool, day: DayKey, calendar: Calendar) -> String {
        guard let date else { return "" }
        let c = calendar.dateComponents([.hour, .minute], from: date)
        var text = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        if DayKey(date, calendar: calendar) != day { text += " (+1)" }
        if adjusted { text += adjustmentMark }
        return text
    }

    public static func row(for day: DaySummary, calendar: Calendar) -> TimesheetRow {
        let journeys = day.journeys
        let first = journeys.first
        let events = first?.events ?? []
        func find(_ type: PunchType, in list: [PunchEvent]) -> PunchEvent? {
            list.first { $0.type == type }
        }
        let entry = find(.entrada, in: events)
        let breakStart = find(.inicioIntervalo, in: events)
        let breakEnd = find(.fimIntervalo, in: events)
        let exit = journeys.last.flatMap { journey in journey.events.last { $0.type == .saida } }

        var notes: [String] = []
        if let holiday = day.holiday { notes.append("Feriado: \(holiday.name)") }
        if let occurrence = day.occurrence {
            notes.append(occurrence.note.isEmpty ? occurrence.kind.label : "\(occurrence.kind.label): \(occurrence.note)")
        }
        if day.isRestDay && journeys.isEmpty { notes.append("Descanso semanal") }
        let hasContract = !day.issues.contains { if case .noContract = $0 { return true } else { return false } }
        if hasContract && !day.isRestDay && !day.isScheduledWorkday && day.holiday == nil
            && day.occurrence == nil && journeys.isEmpty {
            notes.append("Folga")
        }
        if hasContract && !day.isRestDay && !day.isScheduledWorkday && day.holiday == nil && !journeys.isEmpty {
            notes.append("Trabalho em dia de folga")
        }
        if journeys.count > 1 { notes.append("\(journeys.count) jornadas no dia") }
        switch day.status {
        case .incomplete: notes.append("Marcação pendente")
        case .noRecord: notes.append("Sem registro")
        case .ongoing: notes.append("Jornada em andamento")
        default: break
        }
        for issue in day.issues {
            switch issue {
            case .journey, .workedOnHoliday, .noContract: continue
            default: notes.append(issue.label)
            }
        }
        if day.hasAdjustedPunches { notes.append("\(adjustmentMark) horário ajustado") }
        if day.deficitMinutes > 0 { notes.append("Não trabalhadas: \(TimeText.duration(minutes: day.deficitMinutes))") }
        if day.restOrHolidayMinutes > 0 { notes.append("Em domingo/feriado: \(TimeText.duration(minutes: day.restOrHolidayMinutes))") }

        let nonWorking = day.holiday != nil || day.isRestDay || !day.isScheduledWorkday
            || (day.occurrence?.kind.waivesScheduledHours ?? false)

        return TimesheetRow(
            day: day.day,
            weekday: day.weekday,
            entry: time(entry?.date, adjusted: entry?.isAdjusted ?? false, day: day.day, calendar: calendar),
            breakStart: time(breakStart?.date, adjusted: breakStart?.isAdjusted ?? false, day: day.day, calendar: calendar),
            breakEnd: time(breakEnd?.date, adjusted: breakEnd?.isAdjusted ?? false, day: day.day, calendar: calendar),
            exit: time(exit?.date, adjusted: exit?.isAdjusted ?? false, day: day.day, calendar: calendar),
            total: day.workedMinutes > 0 ? TimeText.duration(minutes: day.workedMinutes) : "",
            excess: day.excessMinutes > 0 ? TimeText.duration(minutes: day.excessMinutes) : "",
            observations: notes.joined(separator: "; "),
            isNonWorkingDay: nonWorking,
            hasAdjustment: day.hasAdjustedPunches
        )
    }

    /// CSV com ";" (padrão do Excel em português) e BOM UTF-8.
    public static func csv(_ summary: MonthSummary, employeeName: String, calendar: Calendar) -> String {
        var lines: [String] = []
        lines.append(["Data", "Dia", "Entrada", "Saída intervalo", "Retorno intervalo", "Saída", "Total trabalhado", "Excedente", "Observações"].map(field).joined(separator: ";"))
        for row in rows(summary, calendar: calendar) {
            lines.append([
                row.day.description, row.weekday.name, row.entry, row.breakStart, row.breakEnd, row.exit,
                row.total, row.excess, row.observations,
            ].map(field).joined(separator: ";"))
        }
        lines.append("")
        lines.append(field("Empregada") + ";" + field(employeeName))
        for (label, value) in summaryLines(summary) {
            lines.append(field(label) + ";" + field(value))
        }
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Itens do resumo mensal, na ordem em que aparecem na folha.
    public static func summaryLines(_ s: MonthSummary) -> [(String, String)] {
        var list: [(String, String)] = [
            ("Total de horas previstas", TimeText.duration(minutes: s.expectedMinutes)),
            ("Total de horas trabalhadas", TimeText.duration(minutes: s.workedMinutes)),
            ("Horas excedentes registradas", TimeText.duration(minutes: s.registeredExcessMinutes)),
            ("Horas extraordinárias devidas (estimativa)", TimeText.duration(minutes: s.overtimeDueMinutes)),
            ("Horas não trabalhadas", TimeText.duration(minutes: s.deficitMinutes + s.unjustifiedAbsenceMinutes)),
            ("Faltas justificadas / injustificadas", "\(s.justifiedAbsenceDays) / \(s.unjustifiedAbsenceDays)"),
            ("Feriados trabalhados", "\(s.holidaysWorked)"),
            ("Trabalho em domingo/feriado", TimeText.duration(minutes: s.restOrHolidayMinutes)),
            ("Horas noturnas (22h–5h)", TimeText.duration(minutes: s.nightMinutes)),
            ("Pendências de registro (dias)", "\(s.incompleteDays + s.pendingDays)"),
        ]
        if s.hasCompensationRegime {
            list.append(("Compensadas no mês", TimeText.duration(minutes: s.compensatedMinutes)))
            list.append(("Saldo para banco de horas", TimeText.duration(minutes: s.hourBankMinutes)))
        }
        return list
    }

    static func field(_ value: String) -> String {
        if value.contains(";") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    /// Nome de arquivo: Folha_de_Ponto_Nome_AAAA-MM.pdf
    public static func fileName(employeeName: String, year: Int, month: Int, ext: String) -> String {
        let folded = employeeName.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
        let parts = folded
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
        let name = parts.isEmpty ? "Empregada" : parts.joined(separator: "_")
        return "Folha_de_Ponto_\(name)_" + String(format: "%04d-%02d", year, month) + ".\(ext)"
    }

    /// Identificação do relatório: PC-AAAAMM-V<versão>-<8 primeiros caracteres do hash>.
    /// Versão 0 = folha preliminar.
    public static func reportID(year: Int, month: Int, version: Int, contentHash: String) -> String {
        String(format: "PC-%04d%02d-V%d-", year, month, version) + contentHash.prefix(8).uppercased()
    }
}
