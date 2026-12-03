import Foundation

/// Credencial do PIN guardada no Keychain: nunca guardamos o PIN em si.
public struct PinCredential: Codable, Equatable, Sendable {
    public var saltHex: String
    public var hash: String
    public var iterations: Int

    public init(saltHex: String, hash: String, iterations: Int) {
        self.saltHex = saltHex
        self.hash = hash
        self.iterations = iterations
    }
}

public enum PinHasher {
    public static let defaultIterations = 2_000
    public static let allowedLengths = 4...6

    public static func isValid(_ pin: String) -> Bool {
        allowedLengths.contains(pin.count) && pin.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// PINs óbvios demais (1111, 1234, 4321...).
    public static func isWeak(_ pin: String) -> Bool {
        let digits = pin.compactMap { $0.wholeNumberValue }
        guard digits.count >= 2 else { return true }
        if Set(digits).count == 1 { return true }
        let steps = zip(digits, digits.dropFirst()).map { $1 - $0 }
        return steps.allSatisfy { $0 == 1 } || steps.allSatisfy { $0 == -1 }
    }

    public static func randomSalt(count: Int = 16) -> [UInt8] {
        var generator = SystemRandomNumberGenerator()
        return (0..<count).map { _ in UInt8.random(in: 0...255, using: &generator) }
    }

    public static func derive(pin: String, salt: [UInt8], iterations: Int) -> String {
        var digest = SHA256.hash(salt + Array(pin.utf8))
        if iterations > 1 {
            for _ in 1..<iterations {
                digest = SHA256.hash(digest + salt)
            }
        }
        return SHA256.hex(digest)
    }

    public static func makeCredential(pin: String, iterations: Int = defaultIterations) -> PinCredential {
        let salt = randomSalt()
        return PinCredential(
            saltHex: SHA256.hex(salt),
            hash: derive(pin: pin, salt: salt, iterations: iterations),
            iterations: iterations
        )
    }

    public static func verify(pin: String, credential: PinCredential) -> Bool {
        guard let salt = SHA256.bytes(fromHex: credential.saltHex) else { return false }
        let candidate = derive(pin: pin, salt: salt, iterations: credential.iterations)
        return constantTimeEquals(candidate, credential.hash)
    }

    static func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<x.count {
            diff |= x[i] ^ y[i]
        }
        return diff == 0
    }
}
