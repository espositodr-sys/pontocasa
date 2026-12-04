import XCTest
@testable import PontoCasaCore

final class RemindersTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    // 3/12/2026 é quinta-feira.
    func at(_ h: Int, _ m: Int = 0, day: Int = 3) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))!
    }

    let terms = ContractTerms(
        workdays: [.segunda, .terca, .quinta, .sexta, .sabado],
        startMinute: 8 * 60, endMinute: 17 * 60, breakStartMinute: 12 * 60, breakDurationMinutes: 60, restDay: .domingo
    )

    func testBreakReminderFiveMinutesBefore() {
        let journey: [(type: PunchType, date: Date)] = [(.entrada, at(8))]
        XCTAssertNil(Reminders.active(terms: terms, journey: journey, now: at(11, 54), calendar: calendar))
        let r = Reminders.active(terms: terms, journey: journey, now: at(11, 55), calendar: calendar)
        XCTAssertEqual(r?.kind, .breakStart)
        XCTAssertEqual(r?.minutesLeft, 5)
        XCTAssertEqual(r?.title, "Hora de iniciar seu intervalo")
        XCTAssertEqual(r?.id, "breakStart-03/12/2026")
        // Continua na tela depois do horário, até registrar o intervalo.
        XCTAssertEqual(Reminders.active(terms: terms, journey: journey, now: at(12, 20), calendar: calendar)?.minutesLeft, 0)
        // Já saiu para o intervalo: sem aviso.
        let onBreak: [(type: PunchType, date: Date)] = [(.entrada, at(8)), (.inicioIntervalo, at(11, 58))]
        XCTAssertNil(Reminders.active(terms: terms, journey: onBreak, now: at(12), calendar: calendar))
        // Voltou do intervalo: não avisa de novo.
        let back = onBreak + [(PunchType.fimIntervalo, at(12, 58))]
        XCTAssertNil(Reminders.active(terms: terms, journey: back, now: at(12, 59), calendar: calendar))
    }

    func testEndReminderTenMinutesBefore() {
        let journey: [(type: PunchType, date: Date)] = [(.entrada, at(8)), (.inicioIntervalo, at(12)), (.fimIntervalo, at(13))]
        XCTAssertNil(Reminders.active(terms: terms, journey: journey, now: at(16, 49), calendar: calendar))
        let r = Reminders.active(terms: terms, journey: journey, now: at(16, 50), calendar: calendar)
        XCTAssertEqual(r?.kind, .end)
        XCTAssertEqual(r?.title, "Faltam 10 minutos para o término da sua jornada")
        let late = Reminders.active(terms: terms, journey: journey, now: at(17, 5), calendar: calendar)
        XCTAssertEqual(late?.title, "Sua jornada terminou")
        XCTAssertNil(Reminders.active(terms: terms, journey: journey, now: at(18, 5), calendar: calendar))
        // Depois da saída, nada.
        let done = journey + [(PunchType.saida, at(17))]
        XCTAssertNil(Reminders.active(terms: terms, journey: done, now: at(17, 1), calendar: calendar))
    }

    func testNoRemindersOnDayOffOrWithoutEntry() {
        // 2/12/2026 é quarta-feira: folga.
        let wednesday: [(type: PunchType, date: Date)] = [(.entrada, at(8, day: 2))]
        XCTAssertNil(Reminders.active(terms: terms, journey: wednesday, now: at(11, 58, day: 2), calendar: calendar))
        XCTAssertNil(Reminders.active(terms: terms, journey: [], now: at(11, 58), calendar: calendar))
        XCTAssertNil(Reminders.active(terms: nil, journey: [(.entrada, at(8))], now: at(11, 58), calendar: calendar))
    }

    func testNightShiftEndIsNextDay() {
        let night = ContractTerms(
            workdays: [.quinta], startMinute: 22 * 60, endMinute: 6 * 60, breakStartMinute: 2 * 60,
            breakDurationMinutes: 60, restDay: .domingo
        )
        let journey: [(type: PunchType, date: Date)] = [(.entrada, at(22))]
        let r = Reminders.active(terms: night, journey: journey, now: at(1, 56, day: 4), calendar: calendar)
        XCTAssertEqual(r?.kind, .breakStart)
        XCTAssertEqual(r?.scheduled, at(2, day: 4))
    }

    func testEarlyReturnFromBreak() {
        let journey: [(type: PunchType, date: Date)] = [(.entrada, at(8)), (.inicioIntervalo, at(12))]
        XCTAssertEqual(Reminders.breakMinutesLeft(terms: terms, journey: journey, now: at(12, 40)), 20)
        XCTAssertEqual(Reminders.breakMinutesLeft(terms: terms, journey: journey, now: at(12, 59)), 1)
        XCTAssertNil(Reminders.breakMinutesLeft(terms: terms, journey: journey, now: at(13)))
        XCTAssertNil(Reminders.breakMinutesLeft(terms: terms, journey: [(.entrada, at(8))], now: at(12, 40)))
    }
}
