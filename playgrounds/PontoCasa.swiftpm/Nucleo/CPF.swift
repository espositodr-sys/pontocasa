import Foundation

public enum CPF {
    public static func digits(_ text: String) -> String {
        String(text.filter { $0.isASCII && $0.isNumber })
    }

    public static func isValid(_ text: String) -> Bool {
        let d = digits(text).compactMap { $0.wholeNumberValue }
        guard d.count == 11, Set(d).count > 1 else { return false }
        return checkDigit(d, count: 9) == d[9] && checkDigit(d, count: 10) == d[10]
    }

    static func checkDigit(_ d: [Int], count: Int) -> Int {
        var sum = 0
        for i in 0..<count {
            sum += d[i] * (count + 1 - i)
        }
        let rest = (sum * 10) % 11
        return rest == 10 ? 0 : rest
    }

    /// 52998224725 -> 529.982.247-25
    public static func formatted(_ text: String) -> String {
        let d = Array(digits(text))
        guard d.count == 11 else { return text }
        return "\(String(d[0..<3])).\(String(d[3..<6])).\(String(d[6..<9]))-\(String(d[9..<11]))"
    }
}
