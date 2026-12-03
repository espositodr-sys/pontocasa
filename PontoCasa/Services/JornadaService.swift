import Foundation
import SwiftData
import PontoCasaCore

/// Junta os dados gravados no aparelho e chama o motor de cálculo do núcleo.
@MainActor
enum JornadaService {
    nonisolated static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.locale = Locale(identifier: "pt_BR")
        c.firstWeekday = 2
        return c
    }

    static func contracts(for employeeID: UUID, in context: ModelContext) -> [ContractPeriod] {
        let descriptor = FetchDescriptor<ContractVersion>(
            predicate: #Predicate { $0.employeeID == employeeID },
            sortBy: [SortDescriptor(\.effectiveFrom), SortDescriptor(\.createdAt)]
        )
        let versions = (try? context.fetch(descriptor)) ?? []
        // Se duas versões têm a mesma vigência, vale a cadastrada por último.
        var byDay: [DayKey: ContractPeriod] = [:]
        for version in versions {
            let key = DayKey(version.effectiveFrom, calendar: calendar)
            byDay[key] = ContractPeriod(effectiveFrom: key, terms: version.terms)
        }
        return byDay.values.sorted { $0.effectiveFrom < $1.effectiveFrom }
    }

    /// Marcações válidas para o cálculo: originais com os ajustes aplicados.
    static func punches(for employeeID: UUID, from start: Date, to end: Date, in context: ModelContext) -> [PunchEvent] {
        let descriptor = FetchDescriptor<Punch>(
            predicate: #Predicate { $0.employeeID == employeeID && $0.timestamp >= start && $0.timestamp < end },
            sortBy: [SortDescriptor(\.timestamp)]
        )
        let originals = ((try? context.fetch(descriptor)) ?? []).map {
            OriginalPunch(id: $0.id, type: $0.type, date: $0.timestamp)
        }
        let adjustments = adjustments(for: employeeID, in: context).map(\.input).filter { adjustment in
            // Inclusões fora do período ficam de fora; correções valem para as originais do período.
            guard adjustment.kind == .inclusao, let date = adjustment.date else { return true }
            return date >= start && date < end
        }
        return PunchAdjuster.effectiveEvents(originals: originals, adjustments: adjustments)
            .filter { $0.date >= start && $0.date < end }
    }

    static func adjustments(for employeeID: UUID, in context: ModelContext) -> [PunchAdjustment] {
        let descriptor = FetchDescriptor<PunchAdjustment>(
            predicate: #Predicate { $0.employeeID == employeeID },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    static func occurrences(for employeeID: UUID, in context: ModelContext) -> [DayOccurrence] {
        let descriptor = FetchDescriptor<OccurrenceRecord>(
            predicate: #Predicate { $0.employeeID == employeeID && $0.isCancelled == false },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        return ((try? context.fetch(descriptor)) ?? []).map(\.value)
    }

    static func customHolidays(years: [Int], in context: ModelContext) -> [Holiday] {
        let all = (try? context.fetch(FetchDescriptor<CustomHoliday>())) ?? []
        return years.flatMap { year in all.compactMap { $0.holiday(forYear: year) } }
    }

    static func month(year: Int, month: Int, employee: Employee, context: ModelContext, now: Date = .now) -> MonthSummary {
        let cal = calendar
        let first = DayKey(year: year, month: month, day: 1).startDate(in: cal)
        // Margem de 10 dias para semanas que cruzam o mês e jornadas que passam da meia-noite.
        let start = cal.date(byAdding: .day, value: -10, to: first) ?? first
        let end = cal.date(byAdding: .day, value: 42, to: first) ?? first
        let years = Array(Set([year - 1, year, year + 1]))
        return JornadaCalculator.month(
            year: year,
            month: month,
            punches: punches(for: employee.id, from: start, to: end, in: context),
            contracts: contracts(for: employee.id, in: context),
            occurrences: occurrences(for: employee.id, in: context),
            extraHolidays: customHolidays(years: years, in: context),
            calendar: cal,
            now: now
        )
    }

    /// Resumo só de hoje, para a tela principal.
    static func today(employee: Employee, context: ModelContext, now: Date = .now) -> DaySummary? {
        let cal = calendar
        let today = DayKey(now, calendar: cal)
        let start = today.adding(days: -2, calendar: cal).startDate(in: cal)
        let end = today.adding(days: 2, calendar: cal).startDate(in: cal)
        var holidays = BrazilianHolidays.national(year: today.year, calendar: cal)
        holidays += customHolidays(years: [today.year], in: context)
        return JornadaCalculator.days(
            from: today,
            through: today,
            punches: punches(for: employee.id, from: start, to: end, in: context),
            contracts: contracts(for: employee.id, in: context),
            occurrences: occurrences(for: employee.id, in: context),
            holidays: holidays,
            calendar: cal,
            now: now
        ).first
    }
}
