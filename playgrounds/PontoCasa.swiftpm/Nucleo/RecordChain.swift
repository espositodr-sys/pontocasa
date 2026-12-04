import Foundation

/// Campos de uma marcação que entram no encadeamento de integridade.
public struct ChainFields: Equatable, Sendable {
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

    public init(
        id: UUID,
        employeeID: UUID,
        type: String,
        timestamp: Date,
        timeZoneID: String,
        utcOffsetSeconds: Int,
        deviceID: String,
        network: String,
        createdAt: Date,
        sequence: Int,
        flags: [String]
    ) {
        self.id = id
        self.employeeID = employeeID
        self.type = type
        self.timestamp = timestamp
        self.timeZoneID = timeZoneID
        self.utcOffsetSeconds = utcOffsetSeconds
        self.deviceID = deviceID
        self.network = network
        self.createdAt = createdAt
        self.sequence = sequence
        self.flags = flags
    }
}

/// Um registro já gravado, para verificação da cadeia.
public struct ChainedRecord: Sendable {
    public var fields: ChainFields
    public var previousHash: String
    public var hash: String

    public init(fields: ChainFields, previousHash: String, hash: String) {
        self.fields = fields
        self.previousHash = previousHash
        self.hash = hash
    }
}

public enum ChainIssue: Equatable, Sendable {
    /// O conteúdo do registro não confere com o hash gravado (registro alterado).
    case hashMismatch(sequence: Int)
    /// O registro não aponta para o hash do registro anterior (registro removido ou inserido).
    case brokenLink(sequence: Int)
    /// A numeração sequencial tem lacunas ou repetições.
    case sequenceGap(expected: Int, found: Int)

    public var description: String {
        switch self {
        case .hashMismatch(let s): return "Registro nº \(s) foi alterado após a gravação."
        case .brokenLink(let s): return "Registro nº \(s) não se liga ao registro anterior."
        case .sequenceGap(let e, let f): return "Numeração esperada \(e), encontrada \(f): pode haver registro faltando."
        }
    }
}

/// Encadeamento por hash (SHA-256): cada registro guarda o hash do anterior.
/// Qualquer alteração, exclusão ou inserção posterior fica evidente na verificação.
public enum RecordChain {
    public static let genesisHash = String(repeating: "0", count: 64)
    public static let version = "v1"

    static func millis(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }

    public static func canonicalString(_ f: ChainFields, previousHash: String) -> String {
        let parts: [String] = [
            version,
            String(f.sequence),
            f.id.uuidString.lowercased(),
            f.employeeID.uuidString.lowercased(),
            f.type,
            String(millis(f.timestamp)),
            f.timeZoneID,
            String(f.utcOffsetSeconds),
            f.deviceID,
            f.network,
            String(millis(f.createdAt)),
            f.flags.sorted().joined(separator: ","),
            previousHash,
        ]
        return parts.joined(separator: "|")
    }

    public static func hash(_ fields: ChainFields, previousHash: String) -> String {
        SHA256.hexDigest(canonicalString(fields, previousHash: previousHash))
    }

    /// Verifica uma cadeia ordenada pelo número sequencial.
    public static func verify(_ records: [ChainedRecord]) -> [ChainIssue] {
        var issues: [ChainIssue] = []
        var expectedPrevious = genesisHash
        var expectedSequence = 1

        for record in records {
            if record.fields.sequence != expectedSequence {
                issues.append(.sequenceGap(expected: expectedSequence, found: record.fields.sequence))
            }
            if record.previousHash != expectedPrevious {
                issues.append(.brokenLink(sequence: record.fields.sequence))
            }
            if hash(record.fields, previousHash: record.previousHash) != record.hash {
                issues.append(.hashMismatch(sequence: record.fields.sequence))
            }
            expectedPrevious = record.hash
            expectedSequence = record.fields.sequence + 1
        }
        return issues
    }
}
