import Foundation

// Formato do arquivo de backup do PontoCasa (JSON).
//
// O arquivo traz todos os dados do app: cadastros, versões da jornada,
// marcações originais (com o encadeamento por hash), ajustes, ocorrências,
// feriados, folhas geradas (PDF e CSV) e o histórico de auditoria.
// O PIN da empregada NÃO vai no backup: depois de restaurar, o empregador
// cadastra um PIN novo.
//
// O código de conferência (SHA-256 do conteúdo) detecta arquivo corrompido ou
// alterado por engano. Não é assinatura digital: quem tiver o arquivo e
// conhecimento técnico pode alterá-lo e recalcular o código. As marcações,
// porém, continuam protegidas pela cadeia de hashes, conferida na restauração.

public struct BackupEmployer: Codable, Equatable, Sendable {
    public var fullName: String
    public var cpf: String
    public var address: String
    public var city: String
    public var state: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(fullName: String, cpf: String, address: String, city: String, state: String, createdAt: Date, updatedAt: Date) {
        self.fullName = fullName
        self.cpf = cpf
        self.address = address
        self.city = city
        self.state = state
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct BackupEmployee: Codable, Equatable, Sendable {
    public var id: UUID
    public var fullName: String
    public var cpf: String
    public var admissionDate: Date
    public var role: String
    public var registration: String
    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID, fullName: String, cpf: String, admissionDate: Date, role: String, registration: String, createdAt: Date, updatedAt: Date) {
        self.id = id
        self.fullName = fullName
        self.cpf = cpf
        self.admissionDate = admissionDate
        self.role = role
        self.registration = registration
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct BackupContract: Codable, Equatable, Sendable {
    public var id: UUID
    public var employeeID: UUID
    public var effectiveFrom: Date
    public var workdays: [Int]
    public var startMinute: Int
    public var endMinute: Int
    public var breakStartMinute: Int
    public var breakDurationMinutes: Int
    public var restDay: Int
    public var hasCompensationAgreement: Bool
    public var hasHourBankAgreement: Bool
    public var hasBreakReductionAgreement: Bool
    public var createdAt: Date

    public init(id: UUID, employeeID: UUID, effectiveFrom: Date, workdays: [Int], startMinute: Int, endMinute: Int,
                breakStartMinute: Int, breakDurationMinutes: Int, restDay: Int, hasCompensationAgreement: Bool,
                hasHourBankAgreement: Bool, hasBreakReductionAgreement: Bool, createdAt: Date) {
        self.id = id
        self.employeeID = employeeID
        self.effectiveFrom = effectiveFrom
        self.workdays = workdays
        self.startMinute = startMinute
        self.endMinute = endMinute
        self.breakStartMinute = breakStartMinute
        self.breakDurationMinutes = breakDurationMinutes
        self.restDay = restDay
        self.hasCompensationAgreement = hasCompensationAgreement
        self.hasHourBankAgreement = hasHourBankAgreement
        self.hasBreakReductionAgreement = hasBreakReductionAgreement
        self.createdAt = createdAt
    }
}

public struct BackupPunch: Codable, Equatable, Sendable {
    public var id: UUID
    public var employeeID: UUID
    public var type: String
    public var timestamp: Date
    public var timeZoneID: String
    public var utcOffsetSeconds: Int
    public var deviceID: String
    public var network: String
    public var createdAt: Date
    public var sequence: Int
    public var flags: [String]
    public var previousHash: String
    public var recordHash: String

    public init(fields: ChainFields, previousHash: String, recordHash: String) {
        self.id = fields.id
        self.employeeID = fields.employeeID
        self.type = fields.type
        self.timestamp = fields.timestamp
        self.timeZoneID = fields.timeZoneID
        self.utcOffsetSeconds = fields.utcOffsetSeconds
        self.deviceID = fields.deviceID
        self.network = fields.network
        self.createdAt = fields.createdAt
        self.sequence = fields.sequence
        self.flags = fields.flags
        self.previousHash = previousHash
        self.recordHash = recordHash
    }

    public var fields: ChainFields {
        ChainFields(id: id, employeeID: employeeID, type: type, timestamp: timestamp, timeZoneID: timeZoneID,
                    utcOffsetSeconds: utcOffsetSeconds, deviceID: deviceID, network: network, createdAt: createdAt,
                    sequence: sequence, flags: flags)
    }

    public var chained: ChainedRecord {
        ChainedRecord(fields: fields, previousHash: previousHash, hash: recordHash)
    }
}

public struct BackupOccurrence: Codable, Equatable, Sendable {
    public var id: UUID
    public var employeeID: UUID
    public var year: Int
    public var month: Int
    public var day: Int
    public var kind: String
    public var note: String
    public var createdAt: Date
    public var isCancelled: Bool
    public var cancelledAt: Date?
    public var cancelReason: String

    public init(id: UUID, employeeID: UUID, year: Int, month: Int, day: Int, kind: String, note: String,
                createdAt: Date, isCancelled: Bool, cancelledAt: Date?, cancelReason: String) {
        self.id = id
        self.employeeID = employeeID
        self.year = year
        self.month = month
        self.day = day
        self.kind = kind
        self.note = note
        self.createdAt = createdAt
        self.isCancelled = isCancelled
        self.cancelledAt = cancelledAt
        self.cancelReason = cancelReason
    }
}

public struct BackupHoliday: Codable, Equatable, Sendable {
    public var id: UUID
    public var year: Int
    public var month: Int
    public var day: Int
    public var name: String
    public var scope: String
    public var repeatsYearly: Bool
    public var createdAt: Date

    public init(id: UUID, year: Int, month: Int, day: Int, name: String, scope: String, repeatsYearly: Bool, createdAt: Date) {
        self.id = id
        self.year = year
        self.month = month
        self.day = day
        self.name = name
        self.scope = scope
        self.repeatsYearly = repeatsYearly
        self.createdAt = createdAt
    }
}

public struct BackupAdjustment: Codable, Equatable, Sendable {
    public var id: UUID
    public var employeeID: UUID
    public var kind: String
    public var targetID: UUID?
    public var originalType: String?
    public var originalTimestamp: Date?
    public var type: String
    public var newTimestamp: Date?
    public var justification: String
    public var responsible: String
    public var createdAt: Date
    public var ack: String
    public var ackComment: String
    public var ackAt: Date?
    public var dayYear: Int
    public var dayMonth: Int
    public var dayDay: Int

    public init(id: UUID, employeeID: UUID, kind: String, targetID: UUID?, originalType: String?, originalTimestamp: Date?,
                type: String, newTimestamp: Date?, justification: String, responsible: String, createdAt: Date,
                ack: String, ackComment: String, ackAt: Date?, dayYear: Int, dayMonth: Int, dayDay: Int) {
        self.id = id
        self.employeeID = employeeID
        self.kind = kind
        self.targetID = targetID
        self.originalType = originalType
        self.originalTimestamp = originalTimestamp
        self.type = type
        self.newTimestamp = newTimestamp
        self.justification = justification
        self.responsible = responsible
        self.createdAt = createdAt
        self.ack = ack
        self.ackComment = ackComment
        self.ackAt = ackAt
        self.dayYear = dayYear
        self.dayMonth = dayMonth
        self.dayDay = dayDay
    }
}

public struct BackupReport: Codable, Equatable, Sendable {
    public var id: UUID
    public var employeeID: UUID
    public var year: Int
    public var month: Int
    public var version: Int
    public var status: String
    public var createdAt: Date
    public var reportID: String
    public var contentHash: String
    public var pdfData: Data
    public var csv: String
    public var note: String
    public var reopenedAt: Date?
    public var reopenReason: String

    public init(id: UUID, employeeID: UUID, year: Int, month: Int, version: Int, status: String, createdAt: Date,
                reportID: String, contentHash: String, pdfData: Data, csv: String, note: String,
                reopenedAt: Date?, reopenReason: String) {
        self.id = id
        self.employeeID = employeeID
        self.year = year
        self.month = month
        self.version = version
        self.status = status
        self.createdAt = createdAt
        self.reportID = reportID
        self.contentHash = contentHash
        self.pdfData = pdfData
        self.csv = csv
        self.note = note
        self.reopenedAt = reopenedAt
        self.reopenReason = reopenReason
    }
}

public struct BackupAuditEvent: Codable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    public var kind: String
    public var message: String
    public var isAlert: Bool
    public var relatedID: UUID?

    public init(id: UUID, date: Date, kind: String, message: String, isAlert: Bool, relatedID: UUID?) {
        self.id = id
        self.date = date
        self.kind = kind
        self.message = message
        self.isAlert = isAlert
        self.relatedID = relatedID
    }
}

/// Todos os dados do app.
public struct BackupPayload: Codable, Equatable, Sendable {
    public var employers: [BackupEmployer]
    public var employees: [BackupEmployee]
    public var contracts: [BackupContract]
    public var punches: [BackupPunch]
    public var occurrences: [BackupOccurrence]
    public var holidays: [BackupHoliday]
    public var adjustments: [BackupAdjustment]
    public var reports: [BackupReport]
    public var auditEvents: [BackupAuditEvent]

    public init(employers: [BackupEmployer] = [], employees: [BackupEmployee] = [], contracts: [BackupContract] = [],
                punches: [BackupPunch] = [], occurrences: [BackupOccurrence] = [], holidays: [BackupHoliday] = [],
                adjustments: [BackupAdjustment] = [], reports: [BackupReport] = [], auditEvents: [BackupAuditEvent] = []) {
        self.employers = employers
        self.employees = employees
        self.contracts = contracts
        self.punches = punches.sorted { $0.sequence < $1.sequence }
        self.occurrences = occurrences
        self.holidays = holidays
        self.adjustments = adjustments
        self.reports = reports
        self.auditEvents = auditEvents
    }

    public var isEmpty: Bool {
        employers.isEmpty && employees.isEmpty && punches.isEmpty
    }
}

public struct BackupFile: Codable, Equatable, Sendable {
    public static let formatName = "pontocasa-backup"
    public static let currentFormatVersion = 1

    public var format: String
    public var formatVersion: Int
    public var createdAt: Date
    public var appVersion: String
    public var device: String
    /// SHA-256 (hex) do conteúdo `payload` codificado de forma canônica.
    public var payloadSHA256: String
    public var payload: BackupPayload

    public init(payload: BackupPayload, createdAt: Date, appVersion: String, device: String) {
        self.format = Self.formatName
        self.formatVersion = Self.currentFormatVersion
        self.createdAt = createdAt
        self.appVersion = appVersion
        self.device = device
        self.payload = payload
        self.payloadSHA256 = (try? Backup.payloadHash(payload)) ?? ""
    }
}

/// Resumo mostrado antes de restaurar.
public struct BackupSummary: Equatable, Sendable {
    public var createdAt: Date
    public var employeeNames: [String]
    public var employerName: String?
    public var punchCount: Int
    public var firstPunch: Date?
    public var lastPunch: Date?
    public var adjustmentCount: Int
    public var reportCount: Int
    public var closedMonths: Int
}

public enum BackupProblem: Equatable, Sendable {
    /// O arquivo não é um backup do PontoCasa.
    case notABackup
    /// Backup feito por uma versão mais nova do app.
    case unsupportedVersion(Int)
    /// Conteúdo não confere com o código de conferência (arquivo corrompido ou alterado).
    case checksumMismatch
    /// Backup sem cadastro de empregada ou empregador.
    case missingRegistration
    /// Inconsistências na cadeia de marcações.
    case chain([ChainIssue])

    /// Problemas que impedem a restauração.
    public var isBlocking: Bool {
        switch self {
        case .chain: return false
        default: return true
        }
    }

    public var description: String {
        switch self {
        case .notABackup:
            return "Este arquivo não é um backup do PontoCasa."
        case .unsupportedVersion(let v):
            return "Backup feito por uma versão mais nova do PontoCasa (formato \(v)). Atualize o app antes de restaurar."
        case .checksumMismatch:
            return "O conteúdo do arquivo não confere com o código de conferência: o arquivo pode estar corrompido ou ter sido alterado."
        case .missingRegistration:
            return "O backup não tem o cadastro do empregador e da empregada."
        case .chain(let issues):
            let first = issues.prefix(3).map(\.description).joined(separator: " ")
            return "A verificação das marcações encontrou \(issues.count) inconsistência(s). \(first)"
        }
    }
}

public enum Backup {
    /// Codificador canônico (chaves em ordem, datas como número): o mesmo
    /// conteúdo gera sempre os mesmos bytes, para o código de conferência.
    static func canonicalEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .deferredToDate
        encoder.dataEncodingStrategy = .base64
        return encoder
    }

    public static func payloadHash(_ payload: BackupPayload) throws -> String {
        SHA256.hexDigest(Array(try canonicalEncoder().encode(payload)))
    }

    public static func encode(_ file: BackupFile) throws -> Data {
        try canonicalEncoder().encode(file)
    }

    /// Lê o arquivo. Lança erro se não for JSON de backup.
    public static func decode(_ data: Data) throws -> BackupFile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        decoder.dataDecodingStrategy = .base64
        return try decoder.decode(BackupFile.self, from: data)
    }

    /// Confere o arquivo antes de restaurar.
    public static func validate(_ file: BackupFile) -> [BackupProblem] {
        guard file.format == BackupFile.formatName else { return [.notABackup] }
        guard file.formatVersion <= BackupFile.currentFormatVersion else { return [.unsupportedVersion(file.formatVersion)] }
        var problems: [BackupProblem] = []
        if (try? payloadHash(file.payload)) != file.payloadSHA256 {
            problems.append(.checksumMismatch)
        }
        if file.payload.employers.isEmpty || file.payload.employees.isEmpty {
            problems.append(.missingRegistration)
        }
        let issues = RecordChain.verify(file.payload.punches.sorted { $0.sequence < $1.sequence }.map(\.chained))
        if !issues.isEmpty {
            problems.append(.chain(issues))
        }
        return problems
    }

    public static func summary(_ file: BackupFile) -> BackupSummary {
        let p = file.payload
        let dates = p.punches.map(\.timestamp)
        return BackupSummary(
            createdAt: file.createdAt,
            employeeNames: p.employees.map(\.fullName),
            employerName: p.employers.first?.fullName,
            punchCount: p.punches.count,
            firstPunch: dates.min(),
            lastPunch: dates.max(),
            adjustmentCount: p.adjustments.count,
            reportCount: p.reports.count,
            closedMonths: Set(p.reports.filter { $0.status == "fechado" }.map { $0.year * 100 + $0.month }).count
        )
    }

    /// Nome do arquivo: PontoCasa_Backup_AAAA-MM-DD_HHMM.json
    public static func fileName(date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let stamp = String(format: "%04d-%02d-%02d_%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
        return "PontoCasa_Backup_\(stamp).json"
    }

    /// Quais backups automáticos apagar, mantendo os `keep` mais recentes.
    /// Os nomes seguem `fileName`, então a ordem alfabética é a cronológica.
    public static func autoBackupsToRemove(_ names: [String], keep: Int) -> [String] {
        let backups = names.filter { $0.hasPrefix("PontoCasa_Backup_") && $0.hasSuffix(".json") }.sorted()
        guard backups.count > keep else { return [] }
        return Array(backups.prefix(backups.count - keep))
    }
}
