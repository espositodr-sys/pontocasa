import XCTest
@testable import PontoCasaCore

final class BackupTests: XCTestCase {
    let employeeID = UUID()

    func makePunches(_ count: Int) -> [BackupPunch] {
        var previous = RecordChain.genesisHash
        var result: [BackupPunch] = []
        let types = ["entrada", "inicioIntervalo", "fimIntervalo", "saida"]
        for i in 1...count {
            let date = Date(timeIntervalSince1970: 1_796_000_000 + Double(i) * 3_600.123)
            let fields = ChainFields(
                id: UUID(), employeeID: employeeID, type: types[(i - 1) % 4], timestamp: date,
                timeZoneID: "America/Sao_Paulo", utcOffsetSeconds: -10_800, deviceID: "IPAD", network: "wifi",
                createdAt: date, sequence: i, flags: i == 3 ? ["semWifi"] : []
            )
            let hash = RecordChain.hash(fields, previousHash: previous)
            result.append(BackupPunch(fields: fields, previousHash: previous, recordHash: hash))
            previous = hash
        }
        return result
    }

    func makeFile() -> BackupFile {
        let now = Date(timeIntervalSince1970: 1_796_500_000.987654)
        let payload = BackupPayload(
            employers: [BackupEmployer(fullName: "Carlos", cpf: "529.982.247-25", address: "Rua A, 1", city: "Santarém", state: "PA", createdAt: now, updatedAt: now)],
            employees: [BackupEmployee(id: employeeID, fullName: "Maria José", cpf: "111.444.777-35", admissionDate: now, role: "Empregada doméstica", registration: "001", createdAt: now, updatedAt: now)],
            contracts: [BackupContract(id: UUID(), employeeID: employeeID, effectiveFrom: now, workdays: [2, 3, 4, 5, 6], startMinute: 480, endMinute: 1020, breakStartMinute: 720, breakDurationMinutes: 60, restDay: 1, hasCompensationAgreement: false, hasHourBankAgreement: false, hasBreakReductionAgreement: false, createdAt: now)],
            punches: makePunches(6).reversed(),
            adjustments: [BackupAdjustment(id: UUID(), employeeID: employeeID, kind: "inclusao", targetID: nil, originalType: nil, originalTimestamp: nil, type: "saida", newTimestamp: now, justification: "Esqueceu; saiu às 17h", responsible: "Carlos", createdAt: now, ack: "ciente", ackComment: "", ackAt: now, dayYear: 2026, dayMonth: 11, dayDay: 4)],
            reports: [BackupReport(id: UUID(), employeeID: employeeID, year: 2026, month: 11, version: 1, status: "fechado", createdAt: now, reportID: "PC-202611-V1-ABCDEF12", contentHash: "abc", pdfData: Data([0x25, 0x50, 0x44, 0x46, 0x00, 0xFF]), csv: "\u{FEFF}Data;Dia\r\n", note: "", reopenedAt: nil, reopenReason: "")],
            auditEvents: [BackupAuditEvent(id: UUID(), date: now, kind: "cadastro", message: "Cadastro", isAlert: false, relatedID: nil)]
        )
        return BackupFile(payload: payload, createdAt: now, appVersion: "0.2 (1)", device: "iPad")
    }

    func testRoundTripKeepsEverythingAndValidates() throws {
        let file = makeFile()
        XCTAssertEqual(file.payload.punches.map(\.sequence), [1, 2, 3, 4, 5, 6], "marcações em ordem")
        let data = try Backup.encode(file)
        let decoded = try Backup.decode(data)
        XCTAssertEqual(decoded, file)
        XCTAssertEqual(Backup.validate(decoded), [])
        // Datas com fração de segundo voltam idênticas (o hash das marcações depende disso).
        XCTAssertEqual(decoded.payload.punches[2].timestamp, file.payload.punches[2].timestamp)
        XCTAssertEqual(decoded.payload.reports[0].pdfData, file.payload.reports[0].pdfData)
    }

    func testEncodingIsDeterministic() throws {
        let file = makeFile()
        XCTAssertEqual(try Backup.encode(file), try Backup.encode(Backup.decode(Backup.encode(file))))
    }

    func testEditedFileFailsChecksum() throws {
        var file = try Backup.decode(Backup.encode(makeFile()))
        file.payload.employees[0].fullName = "Outra pessoa"
        XCTAssertEqual(Backup.validate(file), [.checksumMismatch])
        XCTAssertTrue(Backup.validate(file).contains { $0.isBlocking })
    }

    func testTamperedPunchIsReportedEvenWithRecomputedChecksum() throws {
        var file = makeFile()
        file.payload.punches[1].timestamp = file.payload.punches[1].timestamp.addingTimeInterval(-1800)
        file.payloadSHA256 = try Backup.payloadHash(file.payload)
        let problems = Backup.validate(file)
        XCTAssertEqual(problems, [.chain([.hashMismatch(sequence: 2)])])
        XCTAssertFalse(problems[0].isBlocking, "restaura, mas registra o alerta")
    }

    func testRemovedPunchIsReported() throws {
        var file = makeFile()
        file.payload.punches.remove(at: 3)
        file.payloadSHA256 = try Backup.payloadHash(file.payload)
        let problems = Backup.validate(file)
        guard case .chain(let issues) = problems.first else { return XCTFail("esperava problema na cadeia") }
        XCTAssertTrue(issues.contains(.sequenceGap(expected: 4, found: 5)))
        XCTAssertTrue(issues.contains(.brokenLink(sequence: 5)))
    }

    func testRejectsOtherFilesAndNewerFormats() throws {
        XCTAssertThrowsError(try Backup.decode(Data("{\"a\":1}".utf8)))
        var file = makeFile()
        file.format = "outro"
        XCTAssertEqual(Backup.validate(file), [.notABackup])
        file = makeFile()
        file.formatVersion = 99
        XCTAssertEqual(Backup.validate(file), [.unsupportedVersion(99)])
        file = makeFile()
        file.payload.employees = []
        file.payloadSHA256 = try Backup.payloadHash(file.payload)
        XCTAssertEqual(Backup.validate(file), [.missingRegistration])
    }

    func testSummary() {
        let s = Backup.summary(makeFile())
        XCTAssertEqual(s.punchCount, 6)
        XCTAssertEqual(s.employeeNames, ["Maria José"])
        XCTAssertEqual(s.closedMonths, 1)
        XCTAssertNotNil(s.firstPunch)
        XCTAssertLessThan(s.firstPunch!, s.lastPunch!)
    }

    func testFileNameAndRetention() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 9, minute: 5))!
        XCTAssertEqual(Backup.fileName(date: date, calendar: calendar), "PontoCasa_Backup_2026-12-03_0905.json")

        let names = [
            "PontoCasa_Backup_2026-12-03_0905.json", "PontoCasa_Backup_2026-11-30_0800.json",
            "PontoCasa_Backup_2026-12-01_0800.json", "outro.pdf", "PontoCasa_Backup_2026-12-02_0800.json",
        ]
        XCTAssertEqual(Backup.autoBackupsToRemove(names, keep: 3), ["PontoCasa_Backup_2026-11-30_0800.json"])
        XCTAssertEqual(Backup.autoBackupsToRemove(names, keep: 10), [])
    }
}
