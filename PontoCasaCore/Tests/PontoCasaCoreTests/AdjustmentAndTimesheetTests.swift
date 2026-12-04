import XCTest
@testable import PontoCasaCore

final class AdjustmentTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))!
    }

    func testInclusionOfForgottenExit() {
        let entry = OriginalPunch(id: UUID(), type: .entrada, date: at(7, 8))
        let inclusion = AdjustmentInput(id: UUID(), kind: .inclusao, targetID: nil, type: .saida, date: at(7, 17), createdAt: at(8, 9))
        let events = PunchAdjuster.effectiveEvents(originals: [entry], adjustments: [inclusion])
        XCTAssertEqual(events.map(\.type), [.entrada, .saida])
        XCTAssertEqual(events.map(\.isAdjusted), [false, true])
    }

    func testCorrectionReplacesTimeButKeepsOrder() {
        let entry = OriginalPunch(id: UUID(), type: .entrada, date: at(7, 8))
        let exit = OriginalPunch(id: UUID(), type: .saida, date: at(7, 7, 59))
        let fix = AdjustmentInput(id: UUID(), kind: .correcao, targetID: exit.id, type: .saida, date: at(7, 17), createdAt: at(7, 18))
        let events = PunchAdjuster.effectiveEvents(originals: [entry, exit], adjustments: [fix])
        XCTAssertEqual(events.map(\.date), [at(7, 8), at(7, 17)])
        XCTAssertEqual(events.last?.isAdjusted, true)
    }

    func testDisregardWrongButton() {
        let entry = OriginalPunch(id: UUID(), type: .entrada, date: at(7, 8))
        let wrong = OriginalPunch(id: UUID(), type: .saida, date: at(7, 8, 1))
        let drop = AdjustmentInput(id: UUID(), kind: .desconsiderar, targetID: wrong.id, type: .saida, date: nil, createdAt: at(7, 9))
        let events = PunchAdjuster.effectiveEvents(originals: [entry, wrong], adjustments: [drop])
        XCTAssertEqual(events.map(\.type), [.entrada])
    }

    func testLatestAdjustmentWins() {
        let exit = OriginalPunch(id: UUID(), type: .saida, date: at(7, 16))
        let first = AdjustmentInput(id: UUID(), kind: .correcao, targetID: exit.id, type: .saida, date: at(7, 18), createdAt: at(7, 19))
        let second = AdjustmentInput(id: UUID(), kind: .correcao, targetID: exit.id, type: .saida, date: at(7, 17), createdAt: at(7, 20))
        let events = PunchAdjuster.effectiveEvents(originals: [exit], adjustments: [second, first])
        XCTAssertEqual(events.map(\.date), [at(7, 17)])
    }

    func testInclusionCanBeDisregardedLater() {
        let inclusion = AdjustmentInput(id: UUID(), kind: .inclusao, targetID: nil, type: .saida, date: at(7, 17), createdAt: at(8, 9))
        let undo = AdjustmentInput(id: UUID(), kind: .desconsiderar, targetID: inclusion.id, type: .saida, date: nil, createdAt: at(8, 10))
        XCTAssertEqual(PunchAdjuster.effectiveEvents(originals: [], adjustments: [inclusion, undo]), [])
    }

    func testAdjustmentFixesIncompleteDay() {
        let entry = OriginalPunch(id: UUID(), type: .entrada, date: at(7, 8))
        let inclusion = AdjustmentInput(id: UUID(), kind: .inclusao, targetID: nil, type: .saida, date: at(7, 16), createdAt: at(8, 9))
        let events = PunchAdjuster.effectiveEvents(originals: [entry], adjustments: [inclusion])
        let terms = ContractTerms(workdays: [.segunda], startMinute: 480, endMinute: 960, breakStartMinute: 720, breakDurationMinutes: 0, restDay: .domingo)
        let day = DayKey(year: 2026, month: 12, day: 7)
        let summary = JornadaCalculator.days(
            from: day, through: day, punches: events,
            contracts: [ContractPeriod(effectiveFrom: DayKey(year: 2026, month: 1, day: 1), terms: terms)],
            calendar: calendar, now: at(20, 0)
        )[0]
        XCTAssertEqual(summary.status, .complete)
        XCTAssertTrue(summary.hasAdjustedPunches)
    }
}

final class TimesheetTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))!
    }

    func month(_ punches: [PunchEvent]) -> MonthSummary {
        let terms = ContractTerms(
            workdays: [.segunda, .terca, .quarta, .quinta, .sexta],
            startMinute: 480, endMinute: 1020, breakStartMinute: 720, breakDurationMinutes: 60, restDay: .domingo
        )
        return JornadaCalculator.month(
            year: 2026, month: 12, punches: punches,
            contracts: [ContractPeriod(effectiveFrom: DayKey(year: 2026, month: 1, day: 1), terms: terms)],
            calendar: calendar, now: Date(timeIntervalSince1970: 1_900_000_000)
        )
    }

    func testRowsCoverEveryDayOfMonth() {
        let rows = Timesheet.rows(month([]), calendar: calendar)
        XCTAssertEqual(rows.count, 31)
        XCTAssertTrue(rows.first { $0.day.day == 25 }!.observations.contains("Feriado: Natal"))
        XCTAssertTrue(rows.first { $0.day.day == 13 }!.observations.contains("Descanso semanal"))
        XCTAssertTrue(rows.first { $0.day.day == 13 }!.isNonWorkingDay)
        XCTAssertTrue(rows.first { $0.day.day == 7 }!.observations.contains("Sem registro"))
        // Sábado fora da escala: folga.
        XCTAssertEqual(rows.first { $0.day.day == 12 }!.observations, "Folga")
        XCTAssertTrue(rows.first { $0.day.day == 12 }!.isNonWorkingDay)
    }

    /// Duas folgas semanais (quarta e domingo): domingo é o descanso semanal
    /// remunerado; trabalho na quarta conta como hora excedente.
    func testTwoWeeklyDaysOff() {
        let terms = ContractTerms(
            workdays: [.segunda, .terca, .quinta, .sexta, .sabado],
            startMinute: 480, endMinute: 1020, breakStartMinute: 720, breakDurationMinutes: 60, restDay: .domingo
        )
        let punches = [PunchEvent(type: .entrada, date: at(9, 8)), PunchEvent(type: .saida, date: at(9, 12))]
        let summary = JornadaCalculator.month(
            year: 2026, month: 12, punches: punches,
            contracts: [ContractPeriod(effectiveFrom: DayKey(year: 2026, month: 1, day: 1), terms: terms)],
            calendar: calendar, now: Date(timeIntervalSince1970: 1_900_000_000)
        )
        let wednesdayWorked = summary.days.first { $0.day.day == 9 }!
        XCTAssertEqual(wednesdayWorked.excessMinutes, 240)
        XCTAssertEqual(wednesdayWorked.restOrHolidayMinutes, 0)
        let rows = Timesheet.rows(summary, calendar: calendar)
        XCTAssertTrue(rows.first { $0.day.day == 9 }!.observations.contains("Trabalho em dia de folga"))
        XCTAssertEqual(rows.first { $0.day.day == 16 }!.observations, "Folga")
        XCTAssertEqual(rows.first { $0.day.day == 13 }!.observations, "Descanso semanal")
        XCTAssertTrue(rows.first { $0.day.day == 12 }!.observations.contains("Sem registro"), "sábado é dia de trabalho")
        XCTAssertEqual(terms.weeklyMinutes, 40 * 60)
    }

    func testRowTimesAndAdjustmentMark() {
        let punches = [
            PunchEvent(type: .entrada, date: at(7, 8)),
            PunchEvent(type: .inicioIntervalo, date: at(7, 12)),
            PunchEvent(type: .fimIntervalo, date: at(7, 13)),
            PunchEvent(type: .saida, date: at(7, 18, 30), isAdjusted: true),
        ]
        let row = Timesheet.rows(month(punches), calendar: calendar).first { $0.day.day == 7 }!
        XCTAssertEqual(row.entry, "08:00")
        XCTAssertEqual(row.breakStart, "12:00")
        XCTAssertEqual(row.breakEnd, "13:00")
        XCTAssertEqual(row.exit, "18:30*")
        XCTAssertEqual(row.total, "9h30")
        XCTAssertEqual(row.excess, "1h30")
        XCTAssertTrue(row.hasAdjustment)
        XCTAssertTrue(row.observations.contains("horário ajustado"))
    }

    func testExitNextDayIsMarked() {
        let punches = [
            PunchEvent(type: .entrada, date: at(11, 22)),
            PunchEvent(type: .saida, date: at(12, 2)),
        ]
        let row = Timesheet.rows(month(punches), calendar: calendar).first { $0.day.day == 11 }!
        XCTAssertEqual(row.exit, "02:00 (+1)")
    }

    func testCSV() {
        let csv = Timesheet.csv(month([]), employeeName: "Maria; da Silva", calendar: calendar)
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}Data;Dia;Entrada"))
        XCTAssertTrue(csv.contains("25/12/2026;Sexta-feira;;;;;;;Feriado: Natal"))
        XCTAssertTrue(csv.contains("\"Maria; da Silva\""))
    }

    func testFileNameAndReportID() {
        XCTAssertEqual(
            Timesheet.fileName(employeeName: "Maria José da Conceição", year: 2026, month: 3, ext: "pdf"),
            "Folha_de_Ponto_Maria_Jose_Da_Conceicao_2026-03.pdf"
        )
        XCTAssertEqual(
            Timesheet.reportID(year: 2026, month: 12, version: 2, contentHash: "abcdef1234567890"),
            "PC-202612-V2-ABCDEF12"
        )
    }
}
