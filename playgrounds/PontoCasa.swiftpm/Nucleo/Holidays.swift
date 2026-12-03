import Foundation

/// Dia do calendário, independente de fuso (ano, mês, dia).
public struct DayKey: Hashable, Comparable, Codable, Identifiable, Sendable, CustomStringConvertible {
    public var id: String { description }

    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// Início do dia (00:00) no fuso do calendário.
    public func startDate(in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date(timeIntervalSince1970: 0)
    }

    /// Um horário do dia, em minutos desde a meia-noite (pode passar de 1440 para o dia seguinte).
    public func date(atMinute minute: Int, in calendar: Calendar) -> Date {
        let start = startDate(in: calendar)
        let dayOffset = Int((Double(minute) / 1440).rounded(.down))
        let minuteOfDay = minute - dayOffset * 1440
        let base = calendar.date(byAdding: .day, value: dayOffset, to: start) ?? start
        return calendar.date(byAdding: .minute, value: minuteOfDay, to: base) ?? base
    }

    public func adding(days: Int, calendar: Calendar) -> DayKey {
        let date = calendar.date(byAdding: .day, value: days, to: startDate(in: calendar)) ?? startDate(in: calendar)
        return DayKey(date, calendar: calendar)
    }

    public func weekday(in calendar: Calendar) -> Weekday {
        Weekday(rawValue: calendar.component(.weekday, from: startDate(in: calendar))) ?? .domingo
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    /// "03/12/2026"
    public var description: String {
        String(format: "%02d/%02d/%04d", day, month, year)
    }

    public static func daysInMonth(year: Int, month: Int, calendar: Calendar) -> Int {
        let first = DayKey(year: year, month: month, day: 1).startDate(in: calendar)
        return calendar.range(of: .day, in: .month, for: first)?.count ?? 30
    }
}

public enum HolidayScope: String, Codable, CaseIterable, Sendable {
    case nacional
    case estadual
    case municipal

    public var label: String {
        switch self {
        case .nacional: return "Nacional"
        case .estadual: return "Estadual"
        case .municipal: return "Municipal"
        }
    }
}

public struct Holiday: Equatable, Sendable {
    public var day: DayKey
    public var name: String
    public var scope: HolidayScope

    public init(day: DayKey, name: String, scope: HolidayScope) {
        self.day = day
        self.name = name
        self.scope = scope
    }
}

/// Feriados nacionais (Leis 662/1949, 6.802/1980, 10.607/2002 e 14.759/2023).
/// Feriados estaduais e municipais (inclusive Carnaval e Corpus Christi, quando
/// forem feriado na sua cidade) devem ser cadastrados no app.
public enum BrazilianHolidays {
    /// Domingo de Páscoa (algoritmo de Meeus/Jones/Butcher, calendário gregoriano).
    public static func easter(year: Int) -> DayKey {
        let a = year % 19
        let b = year / 100
        let c = year % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1
        return DayKey(year: year, month: month, day: day)
    }

    public static func national(year: Int, calendar: Calendar) -> [Holiday] {
        func fixed(_ month: Int, _ day: Int, _ name: String) -> Holiday {
            Holiday(day: DayKey(year: year, month: month, day: day), name: name, scope: .nacional)
        }
        var list: [Holiday] = [
            fixed(1, 1, "Confraternização Universal"),
            Holiday(day: easter(year: year).adding(days: -2, calendar: calendar), name: "Paixão de Cristo", scope: .nacional),
            fixed(4, 21, "Tiradentes"),
            fixed(5, 1, "Dia do Trabalho"),
            fixed(9, 7, "Independência do Brasil"),
            fixed(10, 12, "Nossa Senhora Aparecida"),
            fixed(11, 2, "Finados"),
            fixed(11, 15, "Proclamação da República"),
            fixed(12, 25, "Natal"),
        ]
        if year >= 2024 {
            list.append(fixed(11, 20, "Dia Nacional de Zumbi e da Consciência Negra"))
        }
        return list.sorted { $0.day < $1.day }
    }
}
