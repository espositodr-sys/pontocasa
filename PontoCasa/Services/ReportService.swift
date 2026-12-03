import Foundation
import SwiftData
import PontoCasaCore

/// Geração da folha mensal, fechamento e retificação.
@MainActor
enum ReportService {
    enum ReportError: LocalizedError {
        case missingRegistration

        var errorDescription: String? {
            switch self {
            case .missingRegistration: return "Cadastro do empregador ou da empregada incompleto."
            }
        }
    }

    static func reports(for employeeID: UUID, year: Int, month: Int, in context: ModelContext) -> [MonthReport] {
        let descriptor = FetchDescriptor<MonthReport>(
            predicate: #Predicate { $0.employeeID == employeeID && $0.year == year && $0.month == month },
            sortBy: [SortDescriptor(\.version), SortDescriptor(\.createdAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Último fechamento válido do mês (não substituído).
    static func currentClosing(for employeeID: UUID, year: Int, month: Int, in context: ModelContext) -> MonthReport? {
        reports(for: employeeID, year: year, month: month, in: context)
            .last { $0.status == .fechado }
    }

    /// Mês fechado e sem retificação aberta: alterações diretas ficam bloqueadas.
    static func isLocked(employeeID: UUID, day: DayKey, in context: ModelContext) -> Bool {
        guard let closing = currentClosing(for: employeeID, year: day.year, month: day.month, in: context) else { return false }
        return closing.reopenedAt == nil
    }

    // MARK: - Geração

    static func makeDocument(
        year: Int, month: Int, employee: Employee, context: ModelContext,
        reportID: String, versionLabel: String, isPreliminary: Bool, now: Date = .now
    ) throws -> (summary: MonthSummary, document: TimesheetDocument, csv: String) {
        guard let employer = (try? context.fetch(FetchDescriptor<Employer>()))?.first else {
            throw ReportError.missingRegistration
        }
        let calendar = JornadaService.calendar
        let summary = JornadaService.month(year: year, month: month, employee: employee, context: context, now: now)
        let lastDay = DayKey(year: year, month: month, day: DayKey.daysInMonth(year: year, month: month, calendar: calendar))
        let contract = PunchRecorder.contract(for: employee.id, on: lastDay.startDate(in: calendar), in: context)

        let adjustments = JornadaService.adjustments(for: employee.id, in: context)
            .filter { $0.dayYear == year && $0.dayMonth == month }
            .map { adjustment -> String in
                var line = "\(adjustment.dayKey) · \(adjustment.kind.label): \(adjustment.summary) · Justificativa: \(adjustment.justification)"
                line += " · Responsável: \(adjustment.responsible) em \(Formatters.dateTime.string(from: adjustment.createdAt))"
                line += " · \(adjustment.ack.label)"
                if !adjustment.ackComment.isEmpty { line += " (\(adjustment.ackComment))" }
                return line
            }

        let document = TimesheetDocument(
            monthTitle: MonthText.title(year: year, month: month),
            employerName: employer.fullName,
            employerCPF: employer.cpf,
            workplace: "\(employer.address), \(employer.city)/\(employer.state)",
            employeeName: employee.fullName,
            employeeCPF: employee.cpf,
            employeeRole: employee.role,
            employeeRegistration: employee.registration,
            contractSummary: contract?.summary ?? "não cadastrada",
            rows: Timesheet.rows(summary, calendar: calendar),
            summaryLines: Timesheet.summaryLines(summary),
            adjustmentLines: adjustments,
            reportID: reportID,
            versionLabel: versionLabel,
            issuedAt: now,
            isPreliminary: isPreliminary
        )
        let csv = Timesheet.csv(summary, employeeName: employee.fullName, calendar: calendar)
        return (summary, document, csv)
    }

    /// Gera a folha (sem gravar), para pré-visualização.
    static func preview(year: Int, month: Int, employee: Employee, context: ModelContext) throws -> (pdf: Data, summary: MonthSummary) {
        let result = try makeDocument(
            year: year, month: month, employee: employee, context: context,
            reportID: "PRÉVIA", versionLabel: "Prévia, sem valor de fechamento", isPreliminary: true
        )
        return (TimesheetPDF.render(result.document), result.summary)
    }

    @discardableResult
    static func generate(
        year: Int, month: Int, employee: Employee, context: ModelContext,
        status: ReportStatus, version: Int, note: String
    ) throws -> MonthReport {
        let calendar = JornadaService.calendar
        // O identificador depende do conteúdo: calcula o CSV antes de montar o PDF.
        let summary = JornadaService.month(year: year, month: month, employee: employee, context: context)
        let csv = Timesheet.csv(summary, employeeName: employee.fullName, calendar: calendar)
        let hash = SHA256.hexDigest(csv)
        let reportID = Timesheet.reportID(year: year, month: month, version: version, contentHash: hash)
        let versionLabel: String
        switch status {
        case .preliminar: versionLabel = "Folha preliminar"
        case .fechado: versionLabel = version == 1 ? "Versão 1 (fechamento)" : "Versão \(version) (retificação)"
        case .substituido: versionLabel = "Versão \(version)"
        }
        let result = try makeDocument(
            year: year, month: month, employee: employee, context: context,
            reportID: reportID, versionLabel: versionLabel, isPreliminary: status == .preliminar
        )
        let report = MonthReport(
            employeeID: employee.id, year: year, month: month, version: version, status: status,
            reportID: reportID, contentHash: hash, pdfData: TimesheetPDF.render(result.document),
            csv: result.csv, note: note
        )
        context.insert(report)
        try context.save()
        return report
    }

    /// Fecha o mês (ou fecha de novo após uma retificação), criando nova versão.
    static func close(year: Int, month: Int, employee: Employee, context: ModelContext) throws -> MonthReport {
        let existing = reports(for: employee.id, year: year, month: month, in: context)
        let previous = existing.last { $0.status == .fechado }
        let nextVersion = (existing.map(\.version).max() ?? 0) + 1
        let note = previous.map { "Retificação da versão \($0.version): \($0.reopenReason)" } ?? "Fechamento do mês"
        let report = try generate(year: year, month: month, employee: employee, context: context,
                                  status: .fechado, version: nextVersion, note: note)
        if let previous {
            previous.statusRaw = ReportStatus.substituido.rawValue
        }
        try context.save()
        context.audit(.fechamento, "\(MonthText.title(year: year, month: month)) fechado: \(report.reportID).", relatedID: report.id)
        return report
    }

    /// Abre uma retificação: permite ajustes num mês fechado. A versão anterior é mantida.
    static func reopen(_ report: MonthReport, reason: String, context: ModelContext) {
        report.reopenedAt = .now
        report.reopenReason = reason
        try? context.save()
        context.audit(.fechamento, "Retificação aberta para \(MonthText.title(year: report.year, month: report.month)): \(reason).",
                      alert: true, relatedID: report.id)
    }

    /// Gera automaticamente a folha preliminar do mês anterior, na primeira
    /// abertura do app depois da virada do mês.
    static func ensurePreviousMonthPreliminary(employee: Employee, context: ModelContext, now: Date = .now) {
        let calendar = JornadaService.calendar
        guard let previous = calendar.date(byAdding: .month, value: -1, to: now) else { return }
        let year = calendar.component(.year, from: previous)
        let month = calendar.component(.month, from: previous)
        let firstOfCurrent = DayKey(year: calendar.component(.year, from: now), month: calendar.component(.month, from: now), day: 1)
        guard employee.admissionDate < firstOfCurrent.startDate(in: calendar) else { return }
        guard reports(for: employee.id, year: year, month: month, in: context).isEmpty else { return }
        if let report = try? generate(year: year, month: month, employee: employee, context: context,
                                      status: .preliminar, version: 0, note: "Gerada automaticamente") {
            context.audit(.fechamento, "Folha preliminar de \(MonthText.title(year: year, month: month)) gerada automaticamente.",
                          relatedID: report.id)
        }
    }

    /// Grava o arquivo numa pasta temporária para compartilhar (AirPrint, Arquivos, WhatsApp, e-mail).
    static func exportURL(data: Data, fileName: String) -> URL? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Exportar", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func files(for report: MonthReport, employee: Employee) -> (pdf: URL?, csv: URL?) {
        let pdfName = Timesheet.fileName(employeeName: employee.fullName, year: report.year, month: report.month, ext: "pdf")
        let csvName = Timesheet.fileName(employeeName: employee.fullName, year: report.year, month: report.month, ext: "csv")
        let suffix = report.version > 1 ? "_v\(report.version)" : (report.version == 0 ? "_preliminar" : "")
        let pdf = exportURL(data: report.pdfData, fileName: pdfName.replacingOccurrences(of: ".pdf", with: "\(suffix).pdf"))
        let csv = exportURL(data: Data(report.csv.utf8), fileName: csvName.replacingOccurrences(of: ".csv", with: "\(suffix).csv"))
        return (pdf, csv)
    }
}
