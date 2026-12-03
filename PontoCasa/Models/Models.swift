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

/// Ocorrência administrativa de um dia (férias, folga, falta, atestado...).
/// Não é apagada: quando lançada por engano, é cancelada com justificativa.
@Model
final class OccurrenceRecord {
    @Attribute(.unique) var id: UUID
    var employeeID: UUID
    var year: Int
    var month: Int
    var day: Int
    var kindRaw: String
    var note: String
    var createdAt: Date
    var isCancelled: Bool
    var cancelledAt: Date?
    var cancelReason: String

    init(employeeID: UUID, day: DayKey, kind: OccurrenceKind, note: String) {
        self.id = UUID()
        self.employeeID = employeeID
        self.year = day.year
        self.month = day.month
        self.day = day.day
        self.kindRaw = kind.rawValue
        self.note = note
        self.createdAt = .now
        self.isCancelled = false
        self.cancelledAt = nil
        self.cancelReason = ""
    }

    var dayKey: DayKey { DayKey(year: year, month: month, day: day) }
    var kind: OccurrenceKind { OccurrenceKind(rawValue: kindRaw) ?? .folga }
    var value: DayOccurrence { DayOccurrence(day: dayKey, kind: kind, note: note) }
}

/// Feriado estadual ou municipal cadastrado pelo empregador.
@Model
final class CustomHoliday {
    @Attribute(.unique) var id: UUID
    var year: Int
    var month: Int
    var day: Int
    var name: String
    var scopeRaw: String
    /// Repete todo ano na mesma data (ex.: aniversário da cidade).
    var repeatsYearly: Bool
    var createdAt: Date

    init(day: DayKey, name: String, scope: HolidayScope, repeatsYearly: Bool) {
        self.id = UUID()
        self.year = day.year
        self.month = day.month
        self.day = day.day
        self.name = name
        self.scopeRaw = scope.rawValue
        self.repeatsYearly = repeatsYearly
        self.createdAt = .now
    }

    var scope: HolidayScope { HolidayScope(rawValue: scopeRaw) ?? .municipal }

    func holiday(forYear target: Int) -> Holiday? {
        if repeatsYearly {
            return Holiday(day: DayKey(year: target, month: month, day: day), name: name, scope: scope)
        }
        return target == year ? Holiday(day: DayKey(year: year, month: month, day: day), name: name, scope: scope) : nil
    }
}

/// Ajuste de marcação: inclusão, correção ou desconsideração. Nunca altera o
/// registro original, que fica permanentemente vinculado ao ajuste.
@Model
final class PunchAdjustment {
    @Attribute(.unique) var id: UUID
    var employeeID: UUID
    var kindRaw: String
    /// Marcação original (ou inclusão anterior) a que o ajuste se refere.
    var targetID: UUID?
    var originalTypeRaw: String?
    var originalTimestamp: Date?
    var typeRaw: String
    var newTimestamp: Date?
    var justification: String
    var responsible: String
    var createdAt: Date
    var ackRaw: String
    var ackComment: String
    var ackAt: Date?
    /// Dia afetado (para listar e para o bloqueio de mês fechado).
    var dayYear: Int
    var dayMonth: Int
    var dayDay: Int

    init(
        employeeID: UUID,
        kind: AdjustmentKind,
        target: Punch?,
        targetAdjustment: PunchAdjustment?,
        type: PunchType,
        newTimestamp: Date?,
        justification: String,
        responsible: String,
        day: DayKey
    ) {
        self.id = UUID()
        self.employeeID = employeeID
        self.kindRaw = kind.rawValue
        self.targetID = target?.id ?? targetAdjustment?.id
        self.originalTypeRaw = target?.typeRaw ?? targetAdjustment?.typeRaw
        self.originalTimestamp = target?.timestamp ?? targetAdjustment?.newTimestamp
        self.typeRaw = type.rawValue
        self.newTimestamp = newTimestamp
        self.justification = justification
        self.responsible = responsible
        self.createdAt = .now
        self.ackRaw = AcknowledgementStatus.pendente.rawValue
        self.ackComment = ""
        self.ackAt = nil
        self.dayYear = day.year
        self.dayMonth = day.month
        self.dayDay = day.day
    }

    var kind: AdjustmentKind { AdjustmentKind(rawValue: kindRaw) ?? .correcao }
    var type: PunchType { PunchType(rawValue: typeRaw) ?? .entrada }
    var originalType: PunchType? { originalTypeRaw.flatMap(PunchType.init(rawValue:)) }
    var ack: AcknowledgementStatus { AcknowledgementStatus(rawValue: ackRaw) ?? .pendente }
    var dayKey: DayKey { DayKey(year: dayYear, month: dayMonth, day: dayDay) }

    var input: AdjustmentInput {
        AdjustmentInput(id: id, kind: kind, targetID: targetID, type: type, date: newTimestamp, createdAt: createdAt)
    }

    /// Descrição curta: "Saída 16:00 → 17:00".
    var summary: String {
        let new = newTimestamp.map { Formatters.shortTime.string(from: $0) } ?? ""
        let old = originalTimestamp.map { Formatters.shortTime.string(from: $0) } ?? ""
        switch kind {
        case .inclusao: return "\(type.label) incluída às \(new)"
        case .correcao:
            let oldLabel = originalType.map { $0 == type ? "" : "\($0.label) → " } ?? ""
            return "\(oldLabel)\(type.label) \(old) → \(new)"
        case .desconsiderar: return "\(originalType?.label ?? type.label) das \(old) desconsiderada"
        }
    }
}

enum ReportStatus: String, Codable {
    case preliminar
    case fechado
    case substituido

    var label: String {
        switch self {
        case .preliminar: return "Preliminar"
        case .fechado: return "Fechada"
        case .substituido: return "Substituída por retificação"
        }
    }
}

/// Folha mensal gerada (preliminar ou fechada). Versões anteriores são mantidas.
@Model
final class MonthReport {
    @Attribute(.unique) var id: UUID
    var employeeID: UUID
    var year: Int
    var month: Int
    /// 0 = preliminar; 1, 2, ... = fechamentos e retificações.
    var version: Int
    var statusRaw: String
    var createdAt: Date
    var reportID: String
    var contentHash: String
    @Attribute(.externalStorage) var pdfData: Data
    var csv: String
    var note: String
    var reopenedAt: Date?
    var reopenReason: String

    init(employeeID: UUID, year: Int, month: Int, version: Int, status: ReportStatus,
         reportID: String, contentHash: String, pdfData: Data, csv: String, note: String) {
        self.id = UUID()
        self.employeeID = employeeID
        self.year = year
        self.month = month
        self.version = version
        self.statusRaw = status.rawValue
        self.createdAt = .now
        self.reportID = reportID
        self.contentHash = contentHash
        self.pdfData = pdfData
        self.csv = csv
        self.note = note
        self.reopenedAt = nil
        self.reopenReason = ""
    }

    var status: ReportStatus { ReportStatus(rawValue: statusRaw) ?? .preliminar }
}

enum AuditKind: String, Codable {
    case cadastro
    case contrato
    case pin
    case marcacao
    case relogio
    case integridade
    case acessoAdministrativo
    case ocorrencia
    case feriado
    case ajuste
    case fechamento
    case backup

    var label: String {
        switch self {
        case .cadastro: return "Cadastro"
        case .contrato: return "Jornada contratual"
        case .pin: return "PIN"
        case .marcacao: return "Marcação"
        case .relogio: return "Relógio"
        case .integridade: return "Integridade"
        case .acessoAdministrativo: return "Acesso administrativo"
        case .ocorrencia: return "Ocorrência"
        case .feriado: return "Feriado"
        case .ajuste: return "Ajuste de marcação"
        case .fechamento: return "Fechamento do mês"
        case .backup: return "Backup e restauração"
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
