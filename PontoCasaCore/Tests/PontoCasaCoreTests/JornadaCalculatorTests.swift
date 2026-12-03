import XCTest
@testable import PontoCasaCore

/// Cenários de teste obrigatórios da especificação (item 16), para as regras de cálculo.
final class JornadaCalculatorTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    /// Segunda a sexta, 8h às 17h, intervalo 12h–13h (8h/dia, 40h/semana), descanso no domingo.
    func regularTerms(breakReduction: Bool = false, compensation: Bool = false, hourBank: Bool = false) -> ContractTerms {
        ContractTerms(
            workdays: [.segunda, .terca, .quarta, .quinta, .sexta],
            startMinute: 8 * 60,
            endMinute: 17 * 60,
            breakStartMinute: 12 * 60,
            breakDurationMinutes: 60,
            restDay: .domingo,
            hasCompensationAgreement: compensation,
            hasHourBankAgreement: hourBank,
            hasBreakReductionAgreement: breakReduction
        )
    }

    func contracts(_ terms: ContractTerms) -> [ContractPeriod] {
        [ContractPeriod(effectiveFrom: DayKey(year: 2026, month: 1, day: 1), terms: terms)]
    }

    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    /// Dia normal: entrada, intervalo e saída nos horários informados (dezembro de 2026).
    func day(_ d: Int, _ entry: (Int, Int), _ breakStart: (Int, Int)?, _ breakEnd: (Int, Int)?, _ exit: (Int, Int)?) -> [PunchEvent] {
        var events = [PunchEvent(type: .entrada, date: at(2026, 12, d, entry.0, entry.1))]
        if let b = breakStart { events.append(PunchEvent(type: .inicioIntervalo, date: at(2026, 12, d, b.0, b.1))) }
        if let b = breakEnd { events.append(PunchEvent(type: .fimIntervalo, date: at(2026, 12, d, b.0, b.1))) }
        if let e = exit {
            let exitDate = e.0 >= 24 ? at(2026, 12, d + 1, e.0 - 24, e.1) : at(2026, 12, d, e.0, e.1)
            events.append(PunchEvent(type: .saida, date: exitDate))
        }
        return events
    }

    let later = Date(timeIntervalSince1970: 1_900_000_000) // 2030: todos os dias de teste já passaram

    func summary(
        _ d: Int,
        _ punches: [PunchEvent],
        terms: ContractTerms? = nil,
        occurrences: [DayOccurrence] = [],
        holidays: [Holiday] = [],
        now: Date? = nil
    ) -> DaySummary {
        let key = DayKey(year: 2026, month: 12, day: d)
        return JornadaCalculator.days(
            from: key, through: key,
            punches: punches,
            contracts: contracts(terms ?? regularTerms()),
            occurrences: occurrences,
            holidays: holidays,
            calendar: calendar,
            now: now ?? later
        )[0]
    }

    // 7 de dezembro de 2026 é segunda-feira.

    func testRegularDay() {
        let s = summary(7, day(7, (8, 0), (12, 0), (13, 0), (17, 0)))
        XCTAssertEqual(s.weekday, .segunda)
        XCTAssertEqual(s.status, .complete)
        XCTAssertEqual(s.expectedMinutes, 480)
        XCTAssertEqual(s.workedMinutes, 480)
        XCTAssertEqual(s.breakMinutes, 60)
        XCTAssertEqual(s.excessMinutes, 0)
        XCTAssertEqual(s.deficitMinutes, 0)
        XCTAssertEqual(s.lateMinutes, 0)
        XCTAssertEqual(s.earlyLeaveMinutes, 0)
        XCTAssertEqual(s.issues, [])
    }

    func testLateEntry() {
        let s = summary(7, day(7, (8, 20), (12, 0), (13, 0), (17, 0)))
        XCTAssertEqual(s.lateMinutes, 20)
        XCTAssertEqual(s.deficitMinutes, 20)
        XCTAssertEqual(s.excessMinutes, 0)
    }

    func testEarlyLeave() {
        let s = summary(7, day(7, (8, 0), (12, 0), (13, 0), (16, 30)))
        XCTAssertEqual(s.earlyLeaveMinutes, 30)
        XCTAssertEqual(s.deficitMinutes, 30)
    }

    func testOvertime() {
        let s = summary(7, day(7, (8, 0), (12, 0), (13, 0), (19, 0)))
        XCTAssertEqual(s.excessMinutes, 120)
        XCTAssertFalse(s.issues.contains { if case .tooMuchOvertime = $0 { return true } else { return false } })

        let tooMuch = summary(7, day(7, (8, 0), (12, 0), (13, 0), (19, 30)))
        XCTAssertEqual(tooMuch.excessMinutes, 150)
        XCTAssertTrue(tooMuch.issues.contains(.tooMuchOvertime(minutes: 150)))
    }

    func testSmallVariationsAreTolerated() {
        let s = summary(7, day(7, (8, 4), (12, 0), (13, 0), (17, 3)))
        XCTAssertEqual(s.workedMinutes, 479)
        XCTAssertEqual(s.lateMinutes, 0)
        XCTAssertEqual(s.deficitMinutes, 0)
        XCTAssertEqual(s.excessMinutes, 0)
    }

    func testShortBreak() {
        let s = summary(7, day(7, (8, 0), (12, 0), (12, 30), (16, 30)))
        XCTAssertEqual(s.breakMinutes, 30)
        XCTAssertEqual(s.suppressedBreakMinutes, 30)
        XCTAssertTrue(s.issues.contains(.shortBreak(missingMinutes: 30)))

        let withAgreement = summary(7, day(7, (8, 0), (12, 0), (12, 30), (16, 30)), terms: regularTerms(breakReduction: true))
        XCTAssertEqual(withAgreement.suppressedBreakMinutes, 0)
    }

    func testNoBreakAtAll() {
        let s = summary(7, day(7, (8, 0), nil, nil, (16, 0)))
        XCTAssertEqual(s.workedMinutes, 480)
        XCTAssertEqual(s.suppressedBreakMinutes, 60)
    }

    func testForgottenExitIsNotInvented() {
        let s = summary(7, day(7, (8, 0), (12, 0), (13, 0), nil))
        XCTAssertEqual(s.status, .incomplete)
        XCTAssertEqual(s.workedMinutes, 240, "só o trecho fechado (8h–12h) é contado")
        XCTAssertEqual(s.deficitMinutes, 0, "não gera débito enquanto houver pendência")
        XCTAssertTrue(s.issues.contains(.journey(.missingExit)))
    }

    func testForgottenEntry() {
        let s = summary(7, [PunchEvent(type: .saida, date: at(2026, 12, 7, 17))])
        XCTAssertEqual(s.status, .incomplete)
        XCTAssertEqual(s.workedMinutes, 0)
        XCTAssertTrue(s.issues.contains(.journey(.missingEntry)))
    }

    func testOngoingJourney() {
        let s = summary(7, day(7, (8, 0), (12, 0), (13, 0), nil), now: at(2026, 12, 7, 14))
        XCTAssertEqual(s.status, .ongoing)
        XCTAssertEqual(s.issues, [])
    }

    func testDuplicatePunchIsIgnored() {
        var punches = day(7, (8, 0), (12, 0), (13, 0), (17, 0))
        punches.append(PunchEvent(type: .entrada, date: at(2026, 12, 7, 8, 1)))
        let s = summary(7, punches)
        XCTAssertEqual(s.status, .complete)
        XCTAssertEqual(s.workedMinutes, 480)
        XCTAssertTrue(s.issues.contains(.possibleDuplicate(count: 1)))
    }

    func testRepeatedEntryAfterLongTimeClosesPreviousJourneyAsIncomplete() {
        let punches = [
            PunchEvent(type: .entrada, date: at(2026, 12, 7, 8)),
            PunchEvent(type: .entrada, date: at(2026, 12, 7, 9)),
            PunchEvent(type: .saida, date: at(2026, 12, 7, 17)),
        ]
        let s = summary(7, punches)
        XCTAssertEqual(s.journeys.count, 2)
        XCTAssertEqual(s.status, .incomplete)
        XCTAssertEqual(s.workedMinutes, 480, "conta só 9h–17h; 8h–9h fica pendente de ajuste")
    }

    func testJourneyCrossingMidnightBelongsToEntryDay() {
        // Sexta 11/12/2026, 22h, até sábado 6h, intervalo 2h–3h.
        let terms = ContractTerms(
            workdays: [.segunda, .terca, .quarta, .quinta, .sexta],
            startMinute: 22 * 60,
            endMinute: 6 * 60,
            breakStartMinute: 2 * 60,
            breakDurationMinutes: 60,
            restDay: .domingo
        )
        let punches = [
            PunchEvent(type: .entrada, date: at(2026, 12, 11, 22)),
            PunchEvent(type: .inicioIntervalo, date: at(2026, 12, 12, 2)),
            PunchEvent(type: .fimIntervalo, date: at(2026, 12, 12, 3)),
            PunchEvent(type: .saida, date: at(2026, 12, 12, 6)),
        ]
        let friday = summary(11, punches, terms: terms)
        XCTAssertEqual(friday.status, .complete)
        XCTAssertEqual(friday.workedMinutes, 420)
        XCTAssertEqual(friday.nightMinutes, 360, "22h–2h e 3h–5h")
        XCTAssertEqual(friday.nightReductionMinutes, 51)
        XCTAssertEqual(friday.creditedMinutes, 471)
        XCTAssertEqual(friday.expectedMinutes, 471, "o previsto também considera a hora noturna reduzida")
        XCTAssertEqual(friday.excessMinutes, 0)
        XCTAssertEqual(friday.lateMinutes, 0)
        XCTAssertEqual(friday.earlyLeaveMinutes, 0)

        let saturday = summary(12, punches, terms: terms)
        XCTAssertEqual(saturday.journeys.count, 0)
        XCTAssertEqual(saturday.workedMinutes, 0)
    }

    func testNightSecondsHelper() {
        let interval = DateInterval(start: at(2026, 12, 7, 21), end: at(2026, 12, 7, 23, 30))
        XCTAssertEqual(JornadaCalculator.nightSeconds(in: interval, calendar: calendar), 90 * 60)
        let early = DateInterval(start: at(2026, 12, 8, 4), end: at(2026, 12, 8, 8))
        XCTAssertEqual(JornadaCalculator.nightSeconds(in: early, calendar: calendar), 60 * 60)
    }

    func testWorkOnHoliday() {
        let christmas = Holiday(day: DayKey(year: 2026, month: 12, day: 25), name: "Natal", scope: .nacional)
        let s = summary(25, day(25, (8, 0), nil, nil, (12, 0)), holidays: [christmas])
        XCTAssertEqual(s.expectedMinutes, 0)
        XCTAssertEqual(s.restOrHolidayMinutes, 240)
        XCTAssertEqual(s.excessMinutes, 0, "não é contado em dobro como extra comum")
        XCTAssertTrue(s.issues.contains(.workedOnHoliday("Natal")))
    }

    func testHolidayWithoutWorkIsNotPending() {
        let christmas = Holiday(day: DayKey(year: 2026, month: 12, day: 25), name: "Natal", scope: .nacional)
        let s = summary(25, [], holidays: [christmas])
        XCTAssertEqual(s.status, .off)
        XCTAssertEqual(s.expectedMinutes, 0)
    }

    func testWorkOnWeeklyRestDay() {
        // 13/12/2026 é domingo.
        let s = summary(13, day(13, (8, 0), nil, nil, (11, 0)))
        XCTAssertEqual(s.weekday, .domingo)
        XCTAssertEqual(s.restOrHolidayMinutes, 180)
        XCTAssertTrue(s.issues.contains(.workedOnRestDay))
    }

    func testWorkOnNonScheduledSaturdayIsExcess() {
        let s = summary(12, day(12, (8, 0), nil, nil, (12, 0)))
        XCTAssertEqual(s.weekday, .sabado)
        XCTAssertEqual(s.expectedMinutes, 0)
        XCTAssertEqual(s.excessMinutes, 240)
    }

    func testMissingDayIsPendingNotUnjustifiedAbsence() {
        let s = summary(7, [])
        XCTAssertEqual(s.status, .noRecord)
        XCTAssertEqual(s.unjustifiedAbsenceMinutes, 0)
        XCTAssertEqual(s.deficitMinutes, 0)
    }

    func testUnjustifiedAbsenceOnlyWhenRegistered() {
        let occ = DayOccurrence(day: DayKey(year: 2026, month: 12, day: 7), kind: .faltaInjustificada)
        let s = summary(7, [], occurrences: [occ])
        XCTAssertEqual(s.status, .unjustifiedAbsence)
        XCTAssertEqual(s.unjustifiedAbsenceMinutes, 480)
    }

    func testVacationWaivesExpectedHours() {
        let occ = DayOccurrence(day: DayKey(year: 2026, month: 12, day: 7), kind: .ferias)
        let s = summary(7, [], occurrences: [occ])
        XCTAssertEqual(s.status, .occurrence)
        XCTAssertEqual(s.expectedMinutes, 0)
        XCTAssertEqual(s.scheduledMinutes, 480)
    }

    func testShortRestBetweenJourneys() {
        let punches = day(7, (8, 0), (12, 0), (13, 0), (23, 0)) + day(8, (8, 0), (12, 0), (13, 0), (17, 0))
        let tuesday = summary(8, punches)
        XCTAssertTrue(tuesday.issues.contains(.shortRestBetweenJourneys(restMinutes: 540)))
    }

    func testFutureDay() {
        let s = summary(31, [], now: at(2026, 12, 7, 10))
        XCTAssertEqual(s.status, .future)
    }

    func testContractVersionChangesMidMonth() {
        var shorter = regularTerms()
        shorter.endMinute = 15 * 60
        let periods = [
            ContractPeriod(effectiveFrom: DayKey(year: 2026, month: 1, day: 1), terms: regularTerms()),
            ContractPeriod(effectiveFrom: DayKey(year: 2026, month: 12, day: 14), terms: shorter),
        ]
        let days = JornadaCalculator.days(
            from: DayKey(year: 2026, month: 12, day: 11),
            through: DayKey(year: 2026, month: 12, day: 14),
            punches: [], contracts: periods, calendar: calendar, now: later
        )
        XCTAssertEqual(days.first?.expectedMinutes, 480)
        XCTAssertEqual(days.last?.expectedMinutes, 360)
    }

    // MARK: - Semana e mês

    func testWeeklyExtraIsNotDuplicated() {
        // Segunda a sexta 8h–18h (1h a mais por dia) e sábado 8h–12h.
        var punches: [PunchEvent] = []
        for d in 7...11 { punches += day(d, (8, 0), (12, 0), (13, 0), (18, 0)) }
        punches += day(12, (8, 0), nil, nil, (12, 0))
        let days = JornadaCalculator.days(
            from: DayKey(year: 2026, month: 12, day: 7),
            through: DayKey(year: 2026, month: 12, day: 13),
            punches: punches, contracts: contracts(regularTerms()), calendar: calendar, now: later
        )
        let weeks = JornadaCalculator.weeks(from: days, calendar: calendar)
        XCTAssertEqual(weeks.count, 1)
        XCTAssertEqual(weeks[0].dailyExcessMinutes, 5 * 60 + 240)
        XCTAssertEqual(weeks[0].weeklyExtraMinutes, 0, "49h trabalhadas, mas as 9h extras já foram contadas por dia")
    }

    func testWeeklyLimitAbove44Hours() {
        // Contrato de 6 dias de 8h (48h): cada dia é normal, mas a semana passa de 44h.
        var terms = regularTerms()
        terms.workdays.insert(.sabado)
        var punches: [PunchEvent] = []
        for d in 7...12 { punches += day(d, (8, 0), (12, 0), (13, 0), (17, 0)) }
        let days = JornadaCalculator.days(
            from: DayKey(year: 2026, month: 12, day: 7),
            through: DayKey(year: 2026, month: 12, day: 13),
            punches: punches, contracts: contracts(terms), calendar: calendar, now: later
        )
        let week = JornadaCalculator.weeks(from: days, calendar: calendar)[0]
        XCTAssertEqual(week.dailyExcessMinutes, 0)
        XCTAssertEqual(week.weeklyExtraMinutes, 240)
    }

    func testMonthLengths() {
        let cases: [(Int, Int, Int)] = [(2026, 2, 28), (2028, 2, 29), (2026, 4, 30), (2026, 12, 31)]
        for (year, month, expected) in cases {
            XCTAssertEqual(DayKey.daysInMonth(year: year, month: month, calendar: calendar), expected)
            let summary = JornadaCalculator.month(
                year: year, month: month, punches: [], contracts: contracts(regularTerms()),
                calendar: calendar, now: later
            )
            XCTAssertEqual(summary.days.count, expected, "\(month)/\(year)")
            XCTAssertEqual(summary.days.first?.day.day, 1)
            XCTAssertEqual(summary.days.last?.day.day, expected)
        }
    }

    func testMonthIncludesNationalHolidays() {
        let summary = JornadaCalculator.month(
            year: 2026, month: 12, punches: [], contracts: contracts(regularTerms()),
            calendar: calendar, now: later
        )
        let christmas = summary.days.first { $0.day.day == 25 }
        XCTAssertEqual(christmas?.holiday?.name, "Natal")
        XCTAssertEqual(christmas?.expectedMinutes, 0)
        // Dezembro de 2026: 23 dias úteis (seg–sex) menos o Natal (sexta) = 22 dias de 8h.
        XCTAssertEqual(summary.expectedMinutes, 22 * 480)
        XCTAssertEqual(summary.pendingDays, 22, "sem marcações, todos ficam pendentes e nenhum vira falta")
        XCTAssertEqual(summary.unjustifiedAbsenceDays, 0)
    }

    func testMonthWithoutCompensationAgreement() {
        let punches = day(7, (8, 0), (12, 0), (13, 0), (19, 0)) + day(8, (8, 0), (12, 0), (13, 0), (16, 0))
        let summary = JornadaCalculator.month(
            year: 2026, month: 12, punches: punches, contracts: contracts(regularTerms()),
            calendar: calendar, now: later
        )
        XCTAssertEqual(summary.registeredExcessMinutes, 120)
        XCTAssertEqual(summary.deficitMinutes, 60)
        XCTAssertFalse(summary.hasCompensationRegime)
        XCTAssertEqual(summary.overtimeDueMinutes, 120)
        XCTAssertEqual(summary.compensatedMinutes, 0)
    }

    func testMonthWithCompensationAgreement() {
        let punches = day(7, (8, 0), (12, 0), (13, 0), (19, 0)) + day(8, (8, 0), (12, 0), (13, 0), (16, 0))
        let summary = JornadaCalculator.month(
            year: 2026, month: 12, punches: punches, contracts: contracts(regularTerms(compensation: true)),
            calendar: calendar, now: later
        )
        XCTAssertTrue(summary.hasCompensationRegime)
        XCTAssertEqual(summary.compensatedMinutes, 60)
        XCTAssertEqual(summary.overtimeDueMinutes, 60)
        XCTAssertEqual(summary.hourBankMinutes, 0)
    }

    func testCompensationAbove40Hours() {
        let split = JornadaCalculator.compensation(registeredMinutes: 50 * 60, deficitMinutes: 5 * 60, hasRegime: true)
        XCTAssertEqual(split.compensated, 300)
        XCTAssertEqual(split.due, 2100)
        XCTAssertEqual(split.bank, 600)

        let none = JornadaCalculator.compensation(registeredMinutes: 50 * 60, deficitMinutes: 5 * 60, hasRegime: false)
        XCTAssertEqual(none.due, 3000)
        XCTAssertEqual(none.bank, 0)
    }

    func testWeekCrossingMonthBoundaryIsAttributedToMonthOfSunday() {
        // Semana de 29/12/2025 (segunda) a 4/1/2026 (domingo): pertence a janeiro.
        var terms = regularTerms()
        terms.workdays.insert(.sabado)
        let dec = JornadaCalculator.month(year: 2025, month: 12, punches: [], contracts: contracts(terms), calendar: calendar, now: later)
        let jan = JornadaCalculator.month(year: 2026, month: 1, punches: [], contracts: contracts(terms), calendar: calendar, now: later)
        XCTAssertFalse(dec.weeks.contains { $0.lastDay == DayKey(year: 2026, month: 1, day: 4) })
        XCTAssertTrue(jan.weeks.contains { $0.firstDay == DayKey(year: 2025, month: 12, day: 29) })
    }
}

final class HolidayTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    func testEaster() {
        XCTAssertEqual(BrazilianHolidays.easter(year: 2025), DayKey(year: 2025, month: 4, day: 20))
        XCTAssertEqual(BrazilianHolidays.easter(year: 2026), DayKey(year: 2026, month: 4, day: 5))
        XCTAssertEqual(BrazilianHolidays.easter(year: 2027), DayKey(year: 2027, month: 3, day: 28))
    }

    func testNationalHolidays2026() {
        let list = BrazilianHolidays.national(year: 2026, calendar: calendar)
        XCTAssertEqual(list.count, 10)
        XCTAssertTrue(list.contains { $0.day == DayKey(year: 2026, month: 4, day: 3) && $0.name == "Paixão de Cristo" })
        XCTAssertTrue(list.contains { $0.day == DayKey(year: 2026, month: 11, day: 20) })
    }

    func testConscienciaNegraOnlyFrom2024() {
        XCTAssertFalse(BrazilianHolidays.national(year: 2023, calendar: calendar).contains { $0.day.month == 11 && $0.day.day == 20 })
        XCTAssertTrue(BrazilianHolidays.national(year: 2024, calendar: calendar).contains { $0.day.month == 11 && $0.day.day == 20 })
    }

    func testDayKeyHelpers() {
        let key = DayKey(year: 2026, month: 12, day: 31)
        XCTAssertEqual(key.adding(days: 1, calendar: calendar), DayKey(year: 2027, month: 1, day: 1))
        XCTAssertEqual(key.description, "31/12/2026")
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 3).weekday(in: calendar), .quinta)
    }
}
