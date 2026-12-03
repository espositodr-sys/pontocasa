import Foundation
import SwiftData
import PontoCasaCore

/// Backup completo dos dados e restauração em um aparelho sem dados.
@MainActor
enum BackupService {
    enum BackupError: LocalizedError {
        case storeNotEmpty
        case invalid([BackupProblem])
        case unreadable

        var errorDescription: String? {
            switch self {
            case .storeNotEmpty:
                return "Este aparelho já tem dados do PontoCasa. A restauração só pode ser feita num app recém-instalado, para nunca misturar nem apagar registros."
            case .invalid(let problems):
                return problems.filter(\.isBlocking).map(\.description).joined(separator: " ")
            case .unreadable:
                return "Não foi possível ler o arquivo. Confira se é um backup do PontoCasa (arquivo .json)."
            }
        }
    }

    static let keepAutomaticBackups = 14
    private static let lastExportKey = "backup.lastExportAt"

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    // MARK: - Pastas

    /// Pasta "Backups" dentro dos Documentos do app (visível no app Arquivos,
    /// em "No meu iPad > PontoCasa").
    static var folder: URL? {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let url = docs.appendingPathComponent("Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func automaticBackups() -> [URL] {
        guard let folder,
              let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        return names.filter { $0.hasPrefix("PontoCasa_Backup_") && $0.hasSuffix(".json") }
            .sorted(by: >)
            .map { folder.appendingPathComponent($0) }
    }

    /// Data do último backup enviado para fora do aparelho (Arquivos, e-mail, AirDrop...).
    static var lastExportAt: Date? {
        get { UserDefaults.standard.object(forKey: lastExportKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastExportKey) }
    }

    /// Lembrete: sem backup externo há mais de 7 dias.
    static var isExportOverdue: Bool {
        guard let last = lastExportAt else { return true }
        return Date().timeIntervalSince(last) > 7 * 24 * 3600
    }

    // MARK: - Backup

    static func makePayload(context: ModelContext) -> BackupPayload {
        func all<T: PersistentModel>(_ type: T.Type) -> [T] {
            (try? context.fetch(FetchDescriptor<T>())) ?? []
        }
        return BackupPayload(
            employers: all(Employer.self).map {
                BackupEmployer(fullName: $0.fullName, cpf: $0.cpf, address: $0.address, city: $0.city, state: $0.state,
                               createdAt: $0.createdAt, updatedAt: $0.updatedAt)
            },
            employees: all(Employee.self).map {
                BackupEmployee(id: $0.id, fullName: $0.fullName, cpf: $0.cpf, admissionDate: $0.admissionDate, role: $0.role,
                               registration: $0.registration, createdAt: $0.createdAt, updatedAt: $0.updatedAt)
            },
            contracts: all(ContractVersion.self).map {
                BackupContract(id: $0.id, employeeID: $0.employeeID, effectiveFrom: $0.effectiveFrom, workdays: $0.workdaysRaw,
                               startMinute: $0.startMinute, endMinute: $0.endMinute, breakStartMinute: $0.breakStartMinute,
                               breakDurationMinutes: $0.breakDurationMinutes, restDay: $0.restDayRaw,
                               hasCompensationAgreement: $0.hasCompensationAgreement, hasHourBankAgreement: $0.hasHourBankAgreement,
                               hasBreakReductionAgreement: $0.hasBreakReductionAgreement, createdAt: $0.createdAt)
            },
            punches: all(Punch.self).map {
                BackupPunch(fields: $0.chainFields, previousHash: $0.previousHash, recordHash: $0.recordHash)
            },
            occurrences: all(OccurrenceRecord.self).map {
                BackupOccurrence(id: $0.id, employeeID: $0.employeeID, year: $0.year, month: $0.month, day: $0.day,
                                 kind: $0.kindRaw, note: $0.note, createdAt: $0.createdAt, isCancelled: $0.isCancelled,
                                 cancelledAt: $0.cancelledAt, cancelReason: $0.cancelReason)
            },
            holidays: all(CustomHoliday.self).map {
                BackupHoliday(id: $0.id, year: $0.year, month: $0.month, day: $0.day, name: $0.name, scope: $0.scopeRaw,
                              repeatsYearly: $0.repeatsYearly, createdAt: $0.createdAt)
            },
            adjustments: all(PunchAdjustment.self).map {
                BackupAdjustment(id: $0.id, employeeID: $0.employeeID, kind: $0.kindRaw, targetID: $0.targetID,
                                 originalType: $0.originalTypeRaw, originalTimestamp: $0.originalTimestamp, type: $0.typeRaw,
                                 newTimestamp: $0.newTimestamp, justification: $0.justification, responsible: $0.responsible,
                                 createdAt: $0.createdAt, ack: $0.ackRaw, ackComment: $0.ackComment, ackAt: $0.ackAt,
                                 dayYear: $0.dayYear, dayMonth: $0.dayMonth, dayDay: $0.dayDay)
            },
            reports: all(MonthReport.self).map {
                BackupReport(id: $0.id, employeeID: $0.employeeID, year: $0.year, month: $0.month, version: $0.version,
                             status: $0.statusRaw, createdAt: $0.createdAt, reportID: $0.reportID, contentHash: $0.contentHash,
                             pdfData: $0.pdfData, csv: $0.csv, note: $0.note, reopenedAt: $0.reopenedAt, reopenReason: $0.reopenReason)
            },
            auditEvents: all(AuditEvent.self).sorted { $0.date < $1.date }.map {
                BackupAuditEvent(id: $0.id, date: $0.date, kind: $0.kindRaw, message: $0.message, isAlert: $0.isAlert,
                                 relatedID: $0.relatedID)
            }
        )
    }

    /// Grava um backup completo na pasta Backups e devolve o arquivo.
    @discardableResult
    static func writeBackup(context: ModelContext, now: Date = .now) throws -> URL {
        guard let folder else { throw BackupError.unreadable }
        let file = BackupFile(payload: makePayload(context: context), createdAt: now, appVersion: appVersion,
                              device: DeviceInfo.description)
        let data = try Backup.encode(file)
        let url = folder.appendingPathComponent(Backup.fileName(date: now, calendar: JornadaService.calendar))
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        prune()
        return url
    }

    /// Backup automático no aparelho, no máximo um por dia. Protege contra
    /// erro no banco de dados, mas NÃO contra perda ou troca do aparelho:
    /// para isso é preciso enviar o backup para fora (Arquivos, e-mail etc.).
    static func automaticBackupIfNeeded(context: ModelContext, now: Date = .now) {
        let hasData = ((try? context.fetchCount(FetchDescriptor<Employee>())) ?? 0) > 0
        guard hasData else { return }
        if let latest = automaticBackups().first,
           let date = (try? latest.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
           now.timeIntervalSince(date) < 20 * 3600 {
            return
        }
        do {
            let url = try writeBackup(context: context, now: now)
            context.audit(.backup, "Backup automático gravado no aparelho: \(url.lastPathComponent).")
        } catch {
            context.audit(.backup, "Falha no backup automático: \(error.localizedDescription)", alert: true)
        }
    }

    private static func prune() {
        guard let folder,
              let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        for name in Backup.autoBackupsToRemove(names, keep: keepAutomaticBackups) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    // MARK: - Recomeçar do zero

    static let resetRequestedKey = "reset.requested"

    /// Apaga todos os dados do app (para recomeçar depois de testes). Antes,
    /// grava um backup completo na pasta Backups, que não é apagada.
    static func eraseAll(context: ModelContext) throws -> URL? {
        let hasData = !isStoreEmpty(context: context)
            || ((try? context.fetchCount(FetchDescriptor<Employer>())) ?? 0) > 0
        let backup = hasData ? try writeBackup(context: context) : nil
        let employees = (try? context.fetch(FetchDescriptor<Employee>())) ?? []
        for employee in employees {
            PinStore.delete(for: employee.id)
        }
        try context.delete(model: Punch.self)
        try context.delete(model: PunchAdjustment.self)
        try context.delete(model: OccurrenceRecord.self)
        try context.delete(model: CustomHoliday.self)
        try context.delete(model: MonthReport.self)
        try context.delete(model: ContractVersion.self)
        try context.delete(model: AuditEvent.self)
        try context.delete(model: Employee.self)
        try context.delete(model: Employer.self)
        try context.save()
        lastExportAt = nil
        return backup
    }

    // MARK: - Restauração

    /// Lê e confere um arquivo escolhido pelo usuário.
    static func read(url: URL) throws -> (file: BackupFile, problems: [BackupProblem]) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let file = try? Backup.decode(data) else {
            throw BackupError.unreadable
        }
        return (file, Backup.validate(file))
    }

    static func isStoreEmpty(context: ModelContext) -> Bool {
        let employees = (try? context.fetchCount(FetchDescriptor<Employee>())) ?? 0
        let punches = (try? context.fetchCount(FetchDescriptor<Punch>())) ?? 0
        return employees == 0 && punches == 0
    }

    /// Restaura todos os dados num app sem dados. Os registros mantêm os
    /// identificadores e os hashes originais.
    static func restore(_ file: BackupFile, context: ModelContext) throws {
        let problems = Backup.validate(file)
        guard !problems.contains(where: \.isBlocking) else { throw BackupError.invalid(problems) }
        guard isStoreEmpty(context: context) else { throw BackupError.storeNotEmpty }

        // Um cadastro inicial interrompido pode ter deixado só o empregador.
        for leftover in (try? context.fetch(FetchDescriptor<Employer>())) ?? [] {
            context.delete(leftover)
        }

        let p = file.payload
        for e in p.employers {
            let model = Employer(fullName: e.fullName, cpf: e.cpf, address: e.address, city: e.city, state: e.state)
            model.createdAt = e.createdAt
            model.updatedAt = e.updatedAt
            context.insert(model)
        }
        for e in p.employees {
            let model = Employee(fullName: e.fullName, cpf: e.cpf, admissionDate: e.admissionDate, role: e.role, registration: e.registration)
            model.id = e.id
            model.createdAt = e.createdAt
            model.updatedAt = e.updatedAt
            context.insert(model)
        }
        for c in p.contracts {
            let terms = ContractTerms(
                workdays: Set(c.workdays.compactMap(Weekday.init(rawValue:))),
                startMinute: c.startMinute, endMinute: c.endMinute, breakStartMinute: c.breakStartMinute,
                breakDurationMinutes: c.breakDurationMinutes, restDay: Weekday(rawValue: c.restDay) ?? .domingo,
                hasCompensationAgreement: c.hasCompensationAgreement, hasHourBankAgreement: c.hasHourBankAgreement,
                hasBreakReductionAgreement: c.hasBreakReductionAgreement
            )
            let model = ContractVersion(employeeID: c.employeeID, effectiveFrom: c.effectiveFrom, terms: terms)
            model.id = c.id
            model.effectiveFrom = c.effectiveFrom
            model.workdaysRaw = c.workdays
            model.createdAt = c.createdAt
            context.insert(model)
        }
        for punch in p.punches {
            context.insert(Punch(fields: punch.fields, previousHash: punch.previousHash, recordHash: punch.recordHash))
        }
        for o in p.occurrences {
            let model = OccurrenceRecord(employeeID: o.employeeID, day: DayKey(year: o.year, month: o.month, day: o.day),
                                         kind: OccurrenceKind(rawValue: o.kind) ?? .folga, note: o.note)
            model.id = o.id
            model.kindRaw = o.kind
            model.createdAt = o.createdAt
            model.isCancelled = o.isCancelled
            model.cancelledAt = o.cancelledAt
            model.cancelReason = o.cancelReason
            context.insert(model)
        }
        for h in p.holidays {
            let model = CustomHoliday(day: DayKey(year: h.year, month: h.month, day: h.day), name: h.name,
                                      scope: HolidayScope(rawValue: h.scope) ?? .municipal, repeatsYearly: h.repeatsYearly)
            model.id = h.id
            model.scopeRaw = h.scope
            model.createdAt = h.createdAt
            context.insert(model)
        }
        for a in p.adjustments {
            let model = PunchAdjustment(
                employeeID: a.employeeID, kind: AdjustmentKind(rawValue: a.kind) ?? .correcao, target: nil, targetAdjustment: nil,
                type: PunchType(rawValue: a.type) ?? .entrada, newTimestamp: a.newTimestamp, justification: a.justification,
                responsible: a.responsible, day: DayKey(year: a.dayYear, month: a.dayMonth, day: a.dayDay)
            )
            model.id = a.id
            model.kindRaw = a.kind
            model.typeRaw = a.type
            model.targetID = a.targetID
            model.originalTypeRaw = a.originalType
            model.originalTimestamp = a.originalTimestamp
            model.createdAt = a.createdAt
            model.ackRaw = a.ack
            model.ackComment = a.ackComment
            model.ackAt = a.ackAt
            context.insert(model)
        }
        for r in p.reports {
            let model = MonthReport(employeeID: r.employeeID, year: r.year, month: r.month, version: r.version,
                                    status: ReportStatus(rawValue: r.status) ?? .preliminar, reportID: r.reportID,
                                    contentHash: r.contentHash, pdfData: r.pdfData, csv: r.csv, note: r.note)
            model.id = r.id
            model.statusRaw = r.status
            model.createdAt = r.createdAt
            model.reopenedAt = r.reopenedAt
            model.reopenReason = r.reopenReason
            context.insert(model)
        }
        for e in p.auditEvents {
            let model = AuditEvent(kind: AuditKind(rawValue: e.kind) ?? .cadastro, message: e.message, isAlert: e.isAlert, relatedID: e.relatedID)
            model.id = e.id
            model.kindRaw = e.kind
            model.date = e.date
            context.insert(model)
        }
        try context.save()

        let created = Formatters.dateTime.string(from: file.createdAt)
        context.audit(.backup, "Dados restaurados do backup de \(created) (\(p.punches.count) marcações), feito no aparelho \(file.device). Novo aparelho: \(DeviceInfo.description).")
        for problem in problems {
            context.audit(.integridade, "Restauração: \(problem.description)", alert: true)
        }
    }
}
