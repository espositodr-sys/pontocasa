import XCTest
@testable import PontoCasaCore

final class SHA256Tests: XCTestCase {
    func testKnownVectors() {
        XCTAssertEqual(
            SHA256.hexDigest(""),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        )
        XCTAssertEqual(
            SHA256.hexDigest("abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
        XCTAssertEqual(
            SHA256.hexDigest("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        )
    }

    func testMultiBlockMessage() {
        let million = [UInt8](repeating: UInt8(ascii: "a"), count: 1_000)
        XCTAssertEqual(
            SHA256.hexDigest(million),
            "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3"
        )
    }

    func testHexRoundTrip() {
        let bytes: [UInt8] = [0, 1, 0xab, 0xff]
        XCTAssertEqual(SHA256.bytes(fromHex: SHA256.hex(bytes)), bytes)
        XCTAssertNil(SHA256.bytes(fromHex: "abc"))
        XCTAssertNil(SHA256.bytes(fromHex: "zz"))
    }
}

final class PunchSequenceTests: XCTestCase {
    func testSuggestionsFollowRegularDay() {
        XCTAssertEqual(PunchSequence.suggestedNext(after: []), .entrada)
        XCTAssertEqual(PunchSequence.suggestedNext(after: [.entrada]), .inicioIntervalo)
        XCTAssertEqual(PunchSequence.suggestedNext(after: [.entrada, .inicioIntervalo]), .fimIntervalo)
        XCTAssertEqual(PunchSequence.suggestedNext(after: [.entrada, .inicioIntervalo, .fimIntervalo]), .saida)
        XCTAssertEqual(PunchSequence.suggestedNext(after: [.entrada, .inicioIntervalo, .fimIntervalo, .saida]), .entrada)
    }

    func testNoBreakExpected() {
        XCTAssertEqual(PunchSequence.suggestedNext(after: [.entrada], expectsBreak: false), .saida)
    }

    func testStatus() {
        XCTAssertEqual(PunchSequence.status(after: []), .foraDaJornada)
        XCTAssertEqual(PunchSequence.status(after: [.entrada]), .trabalhando)
        XCTAssertEqual(PunchSequence.status(after: [.entrada, .inicioIntervalo]), .emIntervalo)
        XCTAssertEqual(PunchSequence.status(after: [.entrada, .saida]), .jornadaEncerrada)
    }

    func testOutOfSequenceIsDetectedButNeverBlocked() {
        XCTAssertFalse(PunchSequence.isOutOfSequence(.entrada, after: []))
        XCTAssertTrue(PunchSequence.isOutOfSequence(.saida, after: []))
        XCTAssertTrue(PunchSequence.isOutOfSequence(.fimIntervalo, after: [.entrada]))
        XCTAssertTrue(PunchSequence.isOutOfSequence(.entrada, after: [.entrada]))
        XCTAssertFalse(PunchSequence.isOutOfSequence(.saida, after: [.entrada]))
    }

    func testDuplicateWindow() {
        let t = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(PunchSequence.isPossibleDuplicate(.entrada, at: t.addingTimeInterval(30), lastType: .entrada, lastDate: t))
        XCTAssertFalse(PunchSequence.isPossibleDuplicate(.entrada, at: t.addingTimeInterval(600), lastType: .entrada, lastDate: t))
        XCTAssertFalse(PunchSequence.isPossibleDuplicate(.saida, at: t.addingTimeInterval(30), lastType: .entrada, lastDate: t))
        XCTAssertFalse(PunchSequence.isPossibleDuplicate(.entrada, at: t, lastType: nil, lastDate: nil))
    }
}

final class RecordChainTests: XCTestCase {
    private func makeChain(count: Int) -> [ChainedRecord] {
        let employee = UUID()
        var previous = RecordChain.genesisHash
        var records: [ChainedRecord] = []
        for i in 1...count {
            let date = Date(timeIntervalSince1970: 1_780_000_000 + Double(i) * 3600)
            let fields = ChainFields(
                id: UUID(),
                employeeID: employee,
                type: PunchType.allCases[(i - 1) % 4].rawValue,
                timestamp: date,
                timeZoneID: "America/Sao_Paulo",
                utcOffsetSeconds: -10_800,
                deviceID: "device",
                network: NetworkStatus.wifi.rawValue,
                createdAt: date,
                sequence: i,
                flags: []
            )
            let hash = RecordChain.hash(fields, previousHash: previous)
            records.append(ChainedRecord(fields: fields, previousHash: previous, hash: hash))
            previous = hash
        }
        return records
    }

    func testIntactChainHasNoIssues() {
        XCTAssertEqual(RecordChain.verify(makeChain(count: 8)), [])
    }

    func testEditedRecordIsDetected() {
        var chain = makeChain(count: 5)
        chain[2].fields.timestamp = chain[2].fields.timestamp.addingTimeInterval(-600)
        XCTAssertEqual(RecordChain.verify(chain), [.hashMismatch(sequence: 3)])
    }

    func testDeletedRecordIsDetected() {
        var chain = makeChain(count: 5)
        chain.remove(at: 1)
        let issues = RecordChain.verify(chain)
        XCTAssertTrue(issues.contains(.sequenceGap(expected: 2, found: 3)))
        XCTAssertTrue(issues.contains(.brokenLink(sequence: 3)))
    }

    func testFlagOrderDoesNotChangeHash() {
        var f = makeChain(count: 1)[0].fields
        f.flags = ["b", "a"]
        let h1 = RecordChain.hash(f, previousHash: RecordChain.genesisHash)
        f.flags = ["a", "b"]
        XCTAssertEqual(h1, RecordChain.hash(f, previousHash: RecordChain.genesisHash))
    }
}

final class PinTests: XCTestCase {
    func testValidation() {
        XCTAssertTrue(PinHasher.isValid("2580"))
        XCTAssertTrue(PinHasher.isValid("135790"))
        XCTAssertFalse(PinHasher.isValid("123"))
        XCTAssertFalse(PinHasher.isValid("1234567"))
        XCTAssertFalse(PinHasher.isValid("12a4"))
    }

    func testWeakPins() {
        XCTAssertTrue(PinHasher.isWeak("1111"))
        XCTAssertTrue(PinHasher.isWeak("1234"))
        XCTAssertTrue(PinHasher.isWeak("4321"))
        XCTAssertFalse(PinHasher.isWeak("2580"))
    }

    func testCredentialRoundTrip() {
        let credential = PinHasher.makeCredential(pin: "2580", iterations: 50)
        XCTAssertTrue(PinHasher.verify(pin: "2580", credential: credential))
        XCTAssertFalse(PinHasher.verify(pin: "2581", credential: credential))
        XCTAssertNotEqual(credential.hash, PinHasher.makeCredential(pin: "2580", iterations: 50).hash, "sal diferente gera hash diferente")
    }
}

final class CPFTests: XCTestCase {
    func testValidation() {
        XCTAssertTrue(CPF.isValid("529.982.247-25"))
        XCTAssertTrue(CPF.isValid("11144477735"))
        XCTAssertFalse(CPF.isValid("529.982.247-24"))
        XCTAssertFalse(CPF.isValid("111.111.111-11"))
        XCTAssertFalse(CPF.isValid("123"))
    }

    func testFormatting() {
        XCTAssertEqual(CPF.formatted("52998224725"), "529.982.247-25")
        XCTAssertEqual(CPF.formatted("123"), "123")
    }
}

final class ClockIntegrityTests: XCTestCase {
    func testNoDriftWhenClocksAgree() {
        let ref = ClockReference(wallClock: Date(timeIntervalSince1970: 1000), monotonicSeconds: 50)
        let drift = ClockIntegrity.drift(since: ref, wallClock: Date(timeIntervalSince1970: 1600), monotonicSeconds: 650)
        XCTAssertEqual(drift, 0)
        XCTAssertFalse(ClockIntegrity.isSignificant(drift))
    }

    func testClockMovedForwardIsDetected() {
        let ref = ClockReference(wallClock: Date(timeIntervalSince1970: 1000), monotonicSeconds: 50)
        let drift = ClockIntegrity.drift(since: ref, wallClock: Date(timeIntervalSince1970: 1000 + 600 + 3600), monotonicSeconds: 650)
        XCTAssertEqual(drift, 3600)
        XCTAssertTrue(ClockIntegrity.isSignificant(drift))
    }

    func testRebootCannotBeCompared() {
        let ref = ClockReference(wallClock: Date(timeIntervalSince1970: 1000), monotonicSeconds: 500)
        XCTAssertNil(ClockIntegrity.drift(since: ref, wallClock: Date(timeIntervalSince1970: 2000), monotonicSeconds: 10))
    }

    func testHTTPDateParsing() {
        let date = ClockIntegrity.parseHTTPDate("Thu, 03 Dec 2026 03:50:30 GMT")
        XCTAssertEqual(date?.timeIntervalSince1970, 1_796_269_830)
    }

    func testDescribe() {
        XCTAssertEqual(ClockIntegrity.describe(30), "30 s adiantado")
        XCTAssertEqual(ClockIntegrity.describe(-300), "5 min atrasado")
        XCTAssertEqual(ClockIntegrity.describe(3900), "1 h 5 min adiantado")
    }
}

final class ContractTests: XCTestCase {
    private func regular() -> ContractTerms {
        ContractTerms(
            workdays: [.segunda, .terca, .quarta, .quinta, .sexta],
            startMinute: 8 * 60,
            endMinute: 17 * 60,
            breakStartMinute: 12 * 60,
            breakDurationMinutes: 60,
            restDay: .domingo
        )
    }

    func testRegularContract() {
        let c = regular()
        XCTAssertEqual(c.dailyMinutes, 480)
        XCTAssertEqual(c.weeklyMinutes, 2400)
        XCTAssertEqual(c.warnings, [])
    }

    func testOvernightSpan() {
        var c = regular()
        c.startMinute = 22 * 60
        c.endMinute = 6 * 60
        c.breakStartMinute = 2 * 60
        XCTAssertEqual(c.spanMinutes, 480)
        XCTAssertEqual(c.dailyMinutes, 420)
        XCTAssertFalse(c.warnings.contains("O intervalo previsto fica fora do horário de trabalho."))
    }

    func testShortBreakNeedsAgreement() {
        var c = regular()
        c.breakDurationMinutes = 30
        XCTAssertTrue(c.warnings.contains { $0.contains("acordo escrito de redução") })
        c.hasBreakReductionAgreement = true
        XCTAssertFalse(c.warnings.contains { $0.contains("acordo escrito de redução") })
    }

    func testLongDayWarns() {
        var c = regular()
        c.endMinute = 19 * 60
        XCTAssertTrue(c.warnings.contains { $0.contains("acima de 8 horas") })
        XCTAssertTrue(c.warnings.contains { $0.contains("acima de 44 horas") })
    }

    func testRestDayConflict() {
        var c = regular()
        c.restDay = .segunda
        XCTAssertTrue(c.warnings.contains { $0.contains("descanso semanal") })
    }

    func testTimeText() {
        XCTAssertEqual(TimeText.hhmm(minuteOfDay: 450), "07:30")
        XCTAssertEqual(TimeText.hhmm(minuteOfDay: 1500), "01:00")
        XCTAssertEqual(TimeText.duration(minutes: 525), "8h45")
        XCTAssertEqual(TimeText.duration(minutes: 480), "8h")
        XCTAssertEqual(TimeText.duration(minutes: -30), "-0h30")
    }
}
