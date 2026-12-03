import SwiftUI
import SwiftData
import PDFKit
import PontoCasaCore

/// Mostra um PDF com PDFKit.
struct PDFKitView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document?.dataRepresentation() != data {
            view.document = PDFDocument(data: data)
        }
    }
}

/// Pré-visualização com botão de compartilhar (imprimir, Arquivos, WhatsApp, e-mail).
struct PDFPreviewSheet: View {
    let title: String
    let data: Data
    let pdfURL: URL?
    let csvURL: URL?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PDFKitView(data: data)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } }
                    ToolbarItemGroup(placement: .primaryAction) {
                        if let csvURL {
                            ShareLink(item: csvURL) { Label("CSV", systemImage: "tablecells") }
                        }
                        if let pdfURL {
                            ShareLink(item: pdfURL) { Label("Compartilhar ou imprimir", systemImage: "square.and.arrow.up") }
                        }
                    }
                }
        }
    }
}

struct PreviewPayload: Identifiable {
    let id = UUID()
    let title: String
    let data: Data
    let pdfURL: URL?
    let csvURL: URL?
}

/// Conferência, fechamento do mês, versões e retificação.
struct MonthCloseView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @Query(sort: \MonthReport.createdAt) private var allReports: [MonthReport]
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var month = Calendar.current.component(.month, from: .now)
    @State private var summary: MonthSummary?
    @State private var preview: PreviewPayload?
    @State private var confirmClose = false
    @State private var reopenTarget: MonthReport?
    @State private var reopenReason = ""
    @State private var error: String?

    init(employee: Employee, year: Int? = nil, month: Int? = nil) {
        self.employee = employee
        let now = Date()
        _year = State(initialValue: year ?? Calendar.current.component(.year, from: now))
        _month = State(initialValue: month ?? Calendar.current.component(.month, from: now))
    }

    private var reports: [MonthReport] {
        allReports
            .filter { $0.employeeID == employee.id && $0.year == year && $0.month == month }
            .sorted { $0.version > $1.version }
    }

    private var currentClosing: MonthReport? {
        reports.first { $0.status == .fechado }
    }

    private var isLocked: Bool {
        currentClosing.map { $0.reopenedAt == nil } ?? false
    }

    private var pendingAcks: Int {
        JornadaService.adjustments(for: employee.id, in: context)
            .filter { $0.dayYear == year && $0.dayMonth == month && $0.ack == .pendente }
            .count
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(MonthText.title(year: year, month: month)).font(.headline)
                    Spacer()
                    Button { shift(1) } label: { Image(systemName: "chevron.right") }
                }
                .buttonStyle(.borderless)
                LabeledContent("Situação", value: statusText)
            }

            if let summary {
                Section {
                    CheckRow(ok: summary.incompleteDays == 0, text: "Dias com marcação faltando: \(summary.incompleteDays)")
                    CheckRow(ok: summary.pendingDays == 0, text: "Dias previstos sem registro: \(summary.pendingDays)")
                    CheckRow(ok: pendingAcks == 0, text: "Ajustes aguardando ciência da empregada: \(pendingAcks)")
                    let alerts = summary.days.filter { !$0.issues.isEmpty }.count
                    CheckRow(ok: alerts == 0, text: "Dias com alertas: \(alerts)", warningOnly: true)
                    TotalRow("Horas trabalhadas", summary.workedMinutes)
                    TotalRow("Horas extras devidas (estimativa)", summary.overtimeDueMinutes, bold: true)
                } header: {
                    Text("Conferência antes do fechamento")
                } footer: {
                    Text("Corrija pendências pelo Calendário (ajustes justificados) ou registre ocorrências. Dias sem registro não viram falta: registre a ocorrência adequada.")
                }
            }

            Section {
                Button {
                    makePreview()
                } label: {
                    Label("Pré-visualizar folha em PDF", systemImage: "doc.richtext")
                }
                if !isLocked {
                    Button {
                        confirmClose = true
                    } label: {
                        Label(currentClosing == nil ? "Fechar mês" : "Fechar retificação (nova versão)", systemImage: "lock.fill")
                    }
                    .disabled(!monthHasEnded)
                }
            } footer: {
                if !monthHasEnded {
                    Text("O fechamento fica disponível depois do último dia do mês.")
                }
            }

            if !reports.isEmpty {
                Section("Folhas geradas") {
                    ForEach(reports) { report in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(report.version == 0 ? "Preliminar" : "Versão \(report.version)").font(.headline)
                                Spacer()
                                Text(report.status.label).font(.caption).foregroundStyle(.secondary)
                            }
                            Text(report.reportID).font(.caption.monospaced())
                            Text("\(Formatters.dateTime.string(from: report.createdAt)) · \(report.note)")
                                .font(.caption).foregroundStyle(.secondary)
                            if let reopened = report.reopenedAt {
                                Text("Retificação aberta em \(Formatters.dateTime.string(from: reopened)): \(report.reopenReason)")
                                    .font(.caption).foregroundStyle(.orange)
                            }
                            HStack {
                                Button("Abrir") { open(report) }
                                if report.status == .fechado && report.reopenedAt == nil {
                                    Spacer()
                                    Button("Abrir retificação") {
                                        reopenReason = ""
                                        reopenTarget = report
                                    }
                                    .foregroundStyle(.orange)
                                }
                            }
                            .buttonStyle(.borderless)
                            .padding(.top, 2)
                        }
                    }
                }
            }

            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Fechamento do mês")
        .onAppear(perform: reload)
        .sheet(item: $preview) { payload in
            PDFPreviewSheet(title: payload.title, data: payload.data, pdfURL: payload.pdfURL, csvURL: payload.csvURL)
        }
        .confirmationDialog("Fechar \(MonthText.title(year: year, month: month))?", isPresented: $confirmClose, titleVisibility: .visible) {
            Button("Fechar mês e gerar a folha") { close() }
            Button("Voltar", role: .cancel) {}
        } message: {
            Text("Depois do fechamento, alterações só por retificação, que gera nova versão e mantém a anterior.")
        }
        .alert("Abrir retificação", isPresented: Binding(get: { reopenTarget != nil }, set: { if !$0 { reopenTarget = nil } })) {
            TextField("Motivo da retificação", text: $reopenReason)
            Button("Abrir retificação") {
                guard let report = reopenTarget, !reopenReason.trimmed.isEmpty else { return }
                ReportService.reopen(report, reason: reopenReason.trimmed, context: context)
                reopenTarget = nil
                reload()
            }
            Button("Voltar", role: .cancel) { reopenTarget = nil }
        } message: {
            Text("Permite fazer ajustes neste mês. Ao fechar de novo, será criada uma nova versão da folha.")
        }
    }

    private var monthHasEnded: Bool {
        let cal = JornadaService.calendar
        let next = DayKey(year: year, month: month, day: DayKey.daysInMonth(year: year, month: month, calendar: cal))
            .adding(days: 1, calendar: cal)
        return Date() >= next.startDate(in: cal)
    }

    private var statusText: String {
        if let closing = currentClosing {
            return closing.reopenedAt == nil ? "Fechado (versão \(closing.version))" : "Em retificação"
        }
        return reports.isEmpty ? "Aberto" : "Aberto (com folha preliminar)"
    }

    private func shift(_ delta: Int) {
        var m = month + delta, y = year
        if m < 1 { m = 12; y -= 1 }
        if m > 12 { m = 1; y += 1 }
        month = m
        year = y
        reload()
    }

    private func reload() {
        error = nil
        summary = JornadaService.month(year: year, month: month, employee: employee, context: context)
    }

    private func makePreview() {
        do {
            let result = try ReportService.preview(year: year, month: month, employee: employee, context: context)
            let name = Timesheet.fileName(employeeName: employee.fullName, year: year, month: month, ext: "pdf")
                .replacingOccurrences(of: ".pdf", with: "_previa.pdf")
            preview = PreviewPayload(title: "Prévia", data: result.pdf,
                                     pdfURL: ReportService.exportURL(data: result.pdf, fileName: name), csvURL: nil)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func open(_ report: MonthReport) {
        let files = ReportService.files(for: report, employee: employee)
        preview = PreviewPayload(title: report.version == 0 ? "Preliminar" : "Versão \(report.version)",
                                 data: report.pdfData, pdfURL: files.pdf, csvURL: files.csv)
    }

    private func close() {
        do {
            let report = try ReportService.close(year: year, month: month, employee: employee, context: context)
            reload()
            open(report)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct CheckRow: View {
    let ok: Bool
    let text: String
    var warningOnly = false

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: ok ? "checkmark.circle.fill" : (warningOnly ? "exclamationmark.triangle.fill" : "xmark.circle.fill"))
                .foregroundStyle(ok ? .green : (warningOnly ? .orange : .red))
        }
    }
}

// MARK: - Ciência da empregada

/// A empregada confere os ajustes pendentes e registra ciência ou discordância com o PIN.
struct AcknowledgementView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @Query(sort: \PunchAdjustment.createdAt) private var all: [PunchAdjustment]
    @State private var target: PunchAdjustment?
    @State private var decision: AcknowledgementStatus = .ciente
    @State private var comment = ""
    @State private var askPin = false

    private var pending: [PunchAdjustment] {
        all.filter { $0.employeeID == employee.id && $0.ack == .pendente }
    }

    private var done: [PunchAdjustment] {
        all.filter { $0.employeeID == employee.id && $0.ack != .pendente }.reversed()
    }

    var body: some View {
        List {
            Section {
                Text("Entregue o aparelho para \(employee.firstName). Para cada ajuste, ela escolhe \"Estou ciente\" ou \"Discordo\" e confirma com o PIN.")
                    .font(.callout)
            }
            Section("Aguardando ciência") {
                if pending.isEmpty {
                    Text("Nenhum ajuste pendente.").foregroundStyle(.secondary)
                }
                ForEach(pending) { adjustment in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(adjustment.dayKey) · \(adjustment.kind.label)").font(.headline)
                        Text(adjustment.summary)
                        Text("Justificativa: \(adjustment.justification)").font(.callout).foregroundStyle(.secondary)
                        HStack {
                            Button("Estou ciente") { start(adjustment, .ciente) }
                                .buttonStyle(.borderedProminent).tint(.green)
                            Button("Discordo") { start(adjustment, .discorda) }
                                .buttonStyle(.bordered).tint(.red)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            if !done.isEmpty {
                Section("Já respondidos") {
                    ForEach(done) { AdjustmentRow(adjustment: $0) }
                }
            }
        }
        .navigationTitle("Ciência dos ajustes")
        .sheet(isPresented: $askPin) {
            if let target {
                AckConfirmView(employee: employee, adjustment: target, decision: decision, comment: $comment) {
                    record(target)
                    askPin = false
                } onCancel: {
                    askPin = false
                }
            }
        }
    }

    private func start(_ adjustment: PunchAdjustment, _ status: AcknowledgementStatus) {
        target = adjustment
        decision = status
        comment = ""
        askPin = true
    }

    private func record(_ adjustment: PunchAdjustment) {
        adjustment.ackRaw = decision.rawValue
        adjustment.ackComment = comment.trimmed
        adjustment.ackAt = .now
        try? context.save()
        context.audit(.ajuste, "\(decision.label) no ajuste de \(adjustment.dayKey): \(adjustment.summary)\(comment.trimmed.isEmpty ? "" : " — \(comment.trimmed)").",
                      alert: decision == .discorda, relatedID: adjustment.id)
    }
}

/// Comentário (obrigatório ao discordar) e PIN da empregada.
struct AckConfirmView: View {
    let employee: Employee
    let adjustment: PunchAdjustment
    let decision: AcknowledgementStatus
    @Binding var comment: String
    let onConfirmed: () -> Void
    let onCancel: () -> Void
    @State private var showPad = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(adjustment.summary)
                    Text("Justificativa: \(adjustment.justification)").foregroundStyle(.secondary)
                }
                Section(decision == .discorda ? "Por que discorda? (obrigatório)" : "Comentário (opcional)") {
                    TextField("Escreva aqui", text: $comment, axis: .vertical).lineLimit(2...5)
                }
                Section {
                    Button(decision == .discorda ? "Confirmar discordância com PIN" : "Confirmar ciência com PIN") {
                        showPad = true
                    }
                    .disabled(decision == .discorda && comment.trimmed.isEmpty)
                }
            }
            .navigationTitle(decision == .discorda ? "Discordo" : "Estou ciente")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancelar", action: onCancel) } }
            .sheet(isPresented: $showPad) {
                PinPadView(employee: employee, type: .entrada, title: "Confirmar com seu PIN") {
                    showPad = false
                    onConfirmed()
                } onCancel: {
                    showPad = false
                }
            }
        }
    }
}

// MARK: - Consulta da empregada

/// A empregada consulta os próprios registros e obtém cópia da folha, com o PIN.
struct EmployeeRecordsView: View {
    let employee: Employee
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \MonthReport.createdAt, order: .reverse) private var reports: [MonthReport]
    @State private var preview: PreviewPayload?

    private var mine: [MonthReport] {
        reports.filter { $0.employeeID == employee.id && $0.status != .substituido }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        MonthSummaryView(employee: employee)
                    } label: {
                        Label("Minhas horas do mês", systemImage: "clock")
                    }
                    NavigationLink {
                        AcknowledgementView(employee: employee)
                    } label: {
                        Label("Ajustes para eu conferir", systemImage: "checkmark.seal")
                    }
                }
                Section("Minhas folhas de ponto") {
                    if mine.isEmpty {
                        Text("Nenhuma folha gerada ainda.").foregroundStyle(.secondary)
                    }
                    ForEach(mine) { report in
                        Button {
                            let files = ReportService.files(for: report, employee: employee)
                            preview = PreviewPayload(title: MonthText.title(year: report.year, month: report.month),
                                                     data: report.pdfData, pdfURL: files.pdf, csvURL: files.csv)
                        } label: {
                            HStack {
                                Text(MonthText.title(year: report.year, month: report.month))
                                Spacer()
                                Text(report.status.label).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Meus registros")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fechar") { dismiss() } } }
            .sheet(item: $preview) { payload in
                PDFPreviewSheet(title: payload.title, data: payload.data, pdfURL: payload.pdfURL, csvURL: payload.csvURL)
            }
        }
    }
}
