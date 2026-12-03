import Foundation
import SwiftData
import PontoCasaCore

/// Grava marcações. Sempre usa a data e a hora do sistema no momento do toque,
/// nunca a hora contratual, e nunca bloqueia registros fora da sequência.
@MainActor
enum PunchRecorder {
    static func lastPunch(in context: ModelContext) -> Punch? {
        var descriptor = FetchDescriptor<Punch>(sortBy: [SortDescriptor(\.sequence, order: .reverse)])
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Marcações das últimas horas, em ordem cronológica, usadas para saber a
    /// situação da jornada em aberto (inclusive se ela passou da meia-noite).
    static func recentPunches(in context: ModelContext, hours: Int = 30, now: Date = .now) -> [Punch] {
        let since = now.addingTimeInterval(-Double(hours) * 3600)
        let descriptor = FetchDescriptor<Punch>(
            predicate: #Predicate { $0.timestamp >= since },
            sortBy: [SortDescriptor(\.timestamp)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    @discardableResult
    static func record(
        _ type: PunchType,
        employee: Employee,
        context: ModelContext,
        network: NetworkStatus,
        clockFlags: [PunchFlag]
    ) throws -> Punch {
        let now = Date()
        let zone = TimeZone.current
        let last = lastPunch(in: context)
        let recentTypes = recentPunches(in: context, now: now).map(\.type)

        var flags = clockFlags
        if PunchSequence.isOutOfSequence(type, after: recentTypes) {
            flags.append(.foraDeSequencia)
        }
        if PunchSequence.isPossibleDuplicate(type, at: now, lastType: last?.type, lastDate: last?.timestamp) {
            flags.append(.possivelDuplicidade)
        }
        if let last, now < last.timestamp {
            flags.append(.horarioAnteriorAoUltimoRegistro)
        }
        switch network {
        case .offline: flags.append(.semConexao)
        case .wifi, .cabo, .desconhecido: break
        case .celular, .outra: flags.append(.semWifi)
        }

        let fields = ChainFields(
            id: UUID(),
            employeeID: employee.id,
            type: type.rawValue,
            timestamp: now,
            timeZoneID: zone.identifier,
            utcOffsetSeconds: zone.secondsFromGMT(for: now),
            deviceID: DeviceInfo.identifier,
            network: network.rawValue,
            createdAt: now,
            sequence: (last?.sequence ?? 0) + 1,
            flags: Array(Set(flags.map(\.rawValue))).sorted()
        )
        let previousHash = last?.recordHash ?? RecordChain.genesisHash
        let hash = RecordChain.hash(fields, previousHash: previousHash)
        let punch = Punch(fields: fields, previousHash: previousHash, recordHash: hash)
        context.insert(punch)
        try context.save()
        return punch
    }

    /// Confere toda a cadeia de registros.
    static func verifyIntegrity(in context: ModelContext) -> (count: Int, issues: [ChainIssue]) {
        let descriptor = FetchDescriptor<Punch>(sortBy: [SortDescriptor(\.sequence)])
        let punches = (try? context.fetch(descriptor)) ?? []
        let records = punches.map {
            ChainedRecord(fields: $0.chainFields, previousHash: $0.previousHash, hash: $0.recordHash)
        }
        return (punches.count, RecordChain.verify(records))
    }

    /// Versão da jornada vigente numa data.
    static func contract(for employeeID: UUID, on date: Date, in context: ModelContext) -> ContractVersion? {
        let descriptor = FetchDescriptor<ContractVersion>(
            predicate: #Predicate { $0.employeeID == employeeID && $0.effectiveFrom <= date },
            sortBy: [SortDescriptor(\.effectiveFrom, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
        return (try? context.fetch(descriptor))?.first
    }
}
