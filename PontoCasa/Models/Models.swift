import Foundation
import SwiftData
import PontoCasaCore

@Model
final class Employer {
    var fullName: String
    var cpf: String
    var address: String
    var city: String
    var state: String
    var createdAt: Date
    var updatedAt: Date

    init(fullName: String, cpf: String, address: String, city: String, state: String) {
        self.fullName = fullName
        self.cpf = cpf
        self.address = address
        self.city = city
        self.state = state
        self.createdAt = .now
        self.updatedAt = .now
    }
}

@Model
final class Employee {
    @Attribute(.unique) var id: UUID
    var fullName: String
    var cpf: String
    var admissionDate: Date
    var role: String
    var registration: String
    var createdAt: Date
    var updatedAt: Date

    init(fullName: String, cpf: String, admissionDate: Date, role: String, registration: String) {
        self.id = UUID()
        self.fullName = fullName
        self.cpf = cpf
        self.admissionDate = admissionDate
        self.role = role
        self.registration = registration
        self.createdAt = .now
        self.updatedAt = .now
    }

    var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }
}

/// Versão da jornada contratual. Uma alteração cria nova versão com nova
/// data de vigência: as anteriores nunca são apagadas.
@Model
final class ContractVersion {
    @Attribute(.unique) var id: UUID
    var employeeID: UUID
    var effectiveFrom: Date
    var workdaysRaw: [Int]
    var startMinute: Int
    var endMinute: Int
    var breakStartMinute: Int
    var breakDurationMinutes: Int
    var restDayRaw: Int
    var hasCompensationAgreement: Bool
    var hasHourBankAgreement: Bool
    var hasBreakReductionAgreement: Bool
    var createdAt: Date

    init(employeeID: UUID, effectiveFrom: Date, terms: ContractTerms) {
        self.id = UUID()
        self.employeeID = employeeID
        self.effectiveFrom = Calendar.current.startOfDay(for: effectiveFrom)
        self.workdaysRaw = terms.workdays.map(\.rawValue).sorted()
        self.startMinute = terms.startMinute
        self.endMinute = terms.endMinute
        self.breakStartMinute = terms.breakStartMinute
        self.breakDurationMinutes = terms.breakDurationMinutes
        self.restDayRaw = terms.restDay.rawValue
        self.hasCompensationAgreement = terms.hasCompensationAgreement
        self.hasHourBankAgreement = terms.hasHourBankAgreement
        self.hasBreakReductionAgreement = terms.hasBreakReductionAgreement
        self.createdAt = .now
    }

    var terms: ContractTerms {
        ContractTerms(
            workdays: Set(workdaysRaw.compactMap(Weekday.init(rawValue:))),
            startMinute: startMinute,
            endMinute: endMinute,
            breakStartMinute: breakStartMinute,
            breakDurationMinutes: breakDurationMinutes,
            restDay: Weekday(rawValue: restDayRaw) ?? .domingo,
            hasCompensationAgreement: hasCompensationAgreement,
            hasHourBankAgreement: hasHourBankAgreement,
            hasBreakReductionAgreement: hasBreakReductionAgreement
        )
    }

    var summary: String {
        let t = terms
        let days = t.workdays.sorted().map(\.shortName).joined(separator: ", ")
        return "\(days) · \(TimeText.hhmm(minuteOfDay: t.startMinute))–\(TimeText.hhmm(minuteOfDay: t.endMinute)) · intervalo \(t.breakDurationMinutes) min · \(TimeText.duration(minutes: t.dailyMinutes))/dia, \(TimeText.duration(minutes: t.weeklyMinutes))/semana"
    }
}

/// Marcação de ponto original. Nenhuma tela do app altera ou apaga este registro.
/// Correções (próximo passo do projeto) serão registros de ajuste vinculados a ele.
@Model
final class Punch {
    @Attribute(.unique) var id: UUID
    var employeeID: UUID
    var typeRaw: String
    var timestamp: Date
    var timeZoneID: String
    var utcOffsetSeconds: Int
    var deviceID: String
    var networkRaw: String
    var createdAt: Date
    var sequence: Int
    var flagsRaw: [String]
    var previousHash: String
    var recordHash: String

    init(fields: ChainFields, previousHash: String, recordHash: String) {
        self.id = fields.id
        self.employeeID = fields.employeeID
        self.typeRaw = fields.type
        self.timestamp = fields.timestamp
        self.timeZoneID = fields.timeZoneID
        self.utcOffsetSeconds = fields.utcOffsetSeconds
        self.deviceID = fields.deviceID
        self.networkRaw = fields.network
        self.createdAt = fields.createdAt
        self.sequence = fields.sequence
        self.flagsRaw = fields.flags
        self.previousHash = previousHash
        self.recordHash = recordHash
    }

    var type: PunchType { PunchType(rawValue: typeRaw) ?? .entrada }
    var network: NetworkStatus { NetworkStatus(rawValue: networkRaw) ?? .desconhecido }
    var flags: [PunchFlag] { flagsRaw.compactMap(PunchFlag.init(rawValue:)) }

    var chainFields: ChainFields {
        ChainFields(
            id: id,
            employeeID: employeeID,
            type: typeRaw,
            timestamp: timestamp,
            timeZoneID: timeZoneID,
            utcOffsetSeconds: utcOffsetSeconds,
            deviceID: deviceID,
            network: networkRaw,
            createdAt: createdAt,
            sequence: sequence,
            flags: flagsRaw
        )
    }

    /// Horário no fuso em que foi registrado.
    var localTimeZone: TimeZone {
        TimeZone(identifier: timeZoneID) ?? TimeZone(secondsFromGMT: utcOffsetSeconds) ?? .current
    }
}

enum AuditKind: String, Codable {
    case cadastro
    case contrato
    case pin
    case marcacao
    case relogio
    case integridade
    case acessoAdministrativo

    var label: String {
        switch self {
        case .cadastro: return "Cadastro"
        case .contrato: return "Jornada contratual"
        case .pin: return "PIN"
        case .marcacao: return "Marcação"
        case .relogio: return "Relógio"
        case .integridade: return "Integridade"
        case .acessoAdministrativo: return "Acesso administrativo"
        }
    }
}

/// Histórico de auditoria (somente inclusão).
@Model
final class AuditEvent {
    @Attribute(.unique) var id: UUID
    var date: Date
    var kindRaw: String
    var message: String
    var isAlert: Bool
    var relatedID: UUID?

    init(kind: AuditKind, message: String, isAlert: Bool = false, relatedID: UUID? = nil) {
        self.id = UUID()
        self.date = .now
        self.kindRaw = kind.rawValue
        self.message = message
        self.isAlert = isAlert
        self.relatedID = relatedID
    }

    var kind: AuditKind { AuditKind(rawValue: kindRaw) ?? .cadastro }
}

extension ModelContext {
    func audit(_ kind: AuditKind, _ message: String, alert: Bool = false, relatedID: UUID? = nil) {
        insert(AuditEvent(kind: kind, message: message, isAlert: alert, relatedID: relatedID))
        try? save()
    }
}
