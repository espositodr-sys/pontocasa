import SwiftUI
import SwiftData
import PontoCasaCore

/// Calendário mensal com indicadores por dia. Tocar num dia abre o detalhe e os ajustes.
struct CalendarView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var month = Calendar.current.component(.month, from: .now)
    @State private var summary: MonthSummary?
    @State private var selected: DayKey?

    init(employee: Employee, year: Int? = nil, month: Int? = nil) {
        self.employee = employee
        let now = Date()
        _year = State(initialValue: year ?? Calendar.current.component(.year, from: now))
        _month = State(initialValue: month ?? Calendar.current.component(.month, from: now))
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left").padding(8) }
                        .accessibilityLabel("Mês anterior")
                    Spacer()
                    VStack(spacing: 2) {
                        Text(MonthText.title(year: year, month: month)).font(.title3.bold())
                        if ReportService.currentClosing(for: employee.id, year: year, month: month, in: context).map({ $0.reopenedAt == nil }) ?? false {
                            Label("Mês fechado", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button { shift(1) } label: { Image(systemName: "chevron.right").padding(8) }
                        .accessibilityLabel("Próximo mês")
                }

                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(Weekday.mondayFirst) { day in
                        Text(day.shortName).font(.caption.bold()).foregroundStyle(.secondary)
                    }
                    ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 64) }
                    ForEach(summary?.days ?? [], id: \.day) { day in
                        Button { selected = day.day } label: { CalendarCell(day: day) }
                            .buttonStyle(.plain)
                    }
                }

                legend
            }
            .padding()
        }
        .navigationTitle("Calendário")
        .onAppear(perform: reload)
        .navigationDestination(item: $selected) { day in
            DayAdjustView(employee: employee, day: day)
                .onDisappear(perform: reload)
        }
    }

    private var leadingBlanks: Int {
        guard let first = summary?.days.first else { return 0 }
        return Weekday.mondayFirst.firstIndex(of: first.weekday) ?? 0
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Legenda").font(.caption.bold())
            LegendItem(color: DayStatus.complete.color, text: "Jornada completa")
            LegendItem(color: DayStatus.incomplete.color, text: "Incompleta ou sem registro")
            LegendItem(color: DayStatus.unjustifiedAbsence.color, text: "Falta injustificada")
            LegendItem(color: DayStatus.occurrence.color, text: "Férias, folga, atestado e outras ocorrências")
            LegendItem(color: .gray, text: "Sem expediente, feriado ou descanso")
            HStack(spacing: 12) {
                Label("Horas extras", systemImage: "plus.circle.fill").foregroundStyle(.green)
                Label("Feriado", systemImage: "star.fill").foregroundStyle(.pink)
                Label("Ajustado", systemImage: "pencil.circle.fill").foregroundStyle(.blue)
            }
            .font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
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
        summary = JornadaService.month(year: year, month: month, employee: employee, context: context)
    }
}

struct LegendItem: View {
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(text).font(.caption)
        }
    }
}

struct CalendarCell: View {
    let day: DaySummary

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 2) {
                Text("\(day.day.day)").font(.callout.bold())
                Spacer(minLength: 0)
                if day.holiday != nil {
                    Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(.pink)
                }
            }
            Spacer(minLength: 0)
            if day.workedMinutes > 0 {
                Text(TimeText.duration(minutes: day.workedMinutes))
                    .font(.caption2)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else if let occurrence = day.occurrence {
                Text(occurrence.kind.label).font(.system(size: 8)).lineLimit(1).minimumScaleFactor(0.6)
            }
            HStack(spacing: 3) {
                Circle().fill(day.status.color).frame(width: 7, height: 7)
                if day.excessMinutes > 0 {
                    Image(systemName: "plus.circle.fill").font(.system(size: 9)).foregroundStyle(.green)
                }
                if day.hasAdjustedPunches {
                    Image(systemName: "pencil.circle.fill").font(.system(size: 9)).foregroundStyle(.blue)
                }
            }
        }
        .padding(5)
        .frame(height: 64)
        .frame(maxWidth: .infinity)
        .background(day.holiday != nil || day.isRestDay ? Color.secondary.opacity(0.08) : Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .opacity(day.status == .future ? 0.5 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(day.weekday.name), dia \(day.day.day): \(day.status.label)")
    }
}

/// Detalhe do dia com marcações originais, ajustes e ações de ajuste.
struct DayAdjustView: View {
    let employee: Employee
    let day: DayKey

    @Environment(\.modelContext) private var context
    @Query(sort: \PunchAdjustment.createdAt) private var allAdjustments: [PunchAdjustment]
    @State private var form: AdjustmentFormRequest?
    @State private var summary: DaySummary?

    private var calendar: Calendar { JornadaService.calendar }

    private var originals: [Punch] {
        let start = day.startDate(in: calendar)
        let end = day.adding(days: 1, calendar: calendar).startDate(in: calendar)
        let id = employee.id
        let descriptor = FetchDescriptor<Punch>(
            predicate: #Predicate { $0.employeeID == id && $0.timestamp >= start && $0.timestamp < end },
            sortBy: [SortDescriptor(\.timestamp)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private var adjustments: [PunchAdjustment] {
        allAdjustments.filter { $0.employeeID == employee.id && $0.dayKey == day }
    }

    private var locked: Bool {
        ReportService.isLocked(employeeID: employee.id, day: day, in: context)
    }

    /// Último ajuste que afeta cada marcação (original ou incluída).
    private func latestAdjustment(for id: UUID) -> PunchAdjustment? {
        adjustments.filter { $0.targetID == id && $0.kind != .inclusao }.max { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        List {
            if locked {
                Section {
                    Label("Mês fechado. Para corrigir, abra uma retificação em \"Fechamento e folha de ponto\".", systemImage: "lock.fill")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Marcações originais") {
                if originals.isEmpty {
                    Text("Nenhuma marcação neste dia.").foregroundStyle(.secondary)
                }
                ForEach(originals) { punch in
                    PunchLine(type: punch.type, date: punch.timestamp, tag: nil, flags: punch.flags.map(\.label),
                              latest: latestAdjustment(for: punch.id))
                        .swipeActions { actions(target: .original(punch)) }
                        .contextMenu { actions(target: .original(punch)) }
                }
            }

            let inclusions = adjustments.filter { $0.kind == .inclusao }
            if !inclusions.isEmpty {
                Section("Marcações incluídas por ajuste") {
                    ForEach(inclusions) { inclusion in
                        PunchLine(type: inclusion.type, date: inclusion.newTimestamp ?? inclusion.createdAt, tag: "incluída",
                                  flags: [], latest: latestAdjustment(for: inclusion.id))
                            .swipeActions { actions(target: .inclusion(inclusion)) }
                            .contextMenu { actions(target: .inclusion(inclusion)) }
                    }
                }
            }

            if !locked {
                Section {
                    Button {
                        form = AdjustmentFormRequest(kind: .inclusao, target: nil)
                    } label: {
                        Label("Incluir marcação esquecida", systemImage: "plus.circle.fill")
                    }
                } footer: {
                    Text("Para corrigir ou desconsiderar uma marcação, deslize-a para a esquerda ou toque e segure. O registro original nunca é apagado.")
                }
            }

            if !adjustments.isEmpty {
                Section("Histórico de ajustes do dia") {
                    ForEach(adjustments) { adjustment in
                        AdjustmentRow(adjustment: adjustment)
                    }
                }
            }

            if let summary {
                Section("Apuração do dia") {
                    LabeledContent("Situação", value: summary.status.label)
                    TotalRow("Previstas", summary.expectedMinutes)
                    TotalRow("Trabalhadas", summary.workedMinutes)
                    if summary.excessMinutes > 0 { TotalRow("Excedentes", summary.excessMinutes) }
                    if summary.deficitMinutes > 0 { TotalRow("Não trabalhadas", summary.deficitMinutes) }
                    ForEach(Array(summary.issues.enumerated()), id: \.offset) { _, issue in
                        Label(issue.label, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                }
            }
        }
        .navigationTitle("\(day.weekday(in: calendar).name), \(day.shortText)")
        .sheet(item: $form, onDismiss: reload) { request in
            NavigationStack {
                AdjustmentFormView(employee: employee, day: day, request: request)
            }
        }
        .onAppear(perform: reload)
    }

    @ViewBuilder
    private func actions(target: AdjustmentTarget) -> some View {
        if !locked {
            Button {
                form = AdjustmentFormRequest(kind: .correcao, target: target)
            } label: { Label("Corrigir", systemImage: "pencil") }
            .tint(.blue)
            Button {
                form = AdjustmentFormRequest(kind: .desconsiderar, target: target)
            } label: { Label("Desconsiderar", systemImage: "xmark.circle") }
            .tint(.orange)
        }
    }

    private func reload() {
        let all = JornadaService.month(year: day.year, month: day.month, employee: employee, context: context)
        summary = all.days.first { $0.day == day }
    }
}

struct PunchLine: View {
    let type: PunchType
    let date: Date
    let tag: String?
    let flags: [String]
    let latest: PunchAdjustment?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Image(systemName: Theme.icon(for: type)).foregroundStyle(Theme.accent(for: type))
                Text(type.label)
                    .strikethrough(latest != nil)
                if let tag { Text(tag).font(.caption).foregroundStyle(.blue) }
                Spacer()
                Text(Formatters.time.string(from: date))
                    .monospacedDigit()
                    .strikethrough(latest != nil)
            }
            if let latest {
                Text(latest.kind == .desconsiderar ? "Desconsiderada por ajuste" : "Vale: \(latest.summary)")
                    .font(.caption)
                    .foregroundStyle(.blue)
            }
            ForEach(flags, id: \.self) { flag in
                Text(flag).font(.caption2).foregroundStyle(.orange)
            }
        }
    }
}

struct AdjustmentRow: View {
    let adjustment: PunchAdjustment

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(adjustment.kind.label).font(.headline)
            Text(adjustment.summary).font(.callout)
            Text("Justificativa: \(adjustment.justification)").font(.callout).foregroundStyle(.secondary)
            Text("Por \(adjustment.responsible) em \(Formatters.dateTime.string(from: adjustment.createdAt))")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Image(systemName: icon).foregroundStyle(color)
                Text(adjustment.ack.label)
                if let at = adjustment.ackAt { Text("· \(Formatters.dateTime.string(from: at))") }
            }
            .font(.caption)
            if !adjustment.ackComment.isEmpty {
                Text("Manifestação da empregada: \(adjustment.ackComment)").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var icon: String {
        switch adjustment.ack {
        case .pendente: return "clock"
        case .ciente: return "checkmark.circle.fill"
        case .discorda: return "exclamationmark.bubble.fill"
        }
    }

    private var color: Color {
        switch adjustment.ack {
        case .pendente: return .orange
        case .ciente: return .green
        case .discorda: return .red
        }
    }
}

enum AdjustmentTarget {
    case original(Punch)
    case inclusion(PunchAdjustment)

    var type: PunchType {
        switch self {
        case .original(let punch): return punch.type
        case .inclusion(let adjustment): return adjustment.type
        }
    }

    var date: Date {
        switch self {
        case .original(let punch): return punch.timestamp
        case .inclusion(let adjustment): return adjustment.newTimestamp ?? adjustment.createdAt
        }
    }
}

struct AdjustmentFormRequest: Identifiable {
    let id = UUID()
    let kind: AdjustmentKind
    let target: AdjustmentTarget?
}

struct AdjustmentFormView: View {
    let employee: Employee
    let day: DayKey
    let request: AdjustmentFormRequest

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var employers: [Employer]
    @State private var type: PunchType = .entrada
    @State private var time = Date()
    @State private var justification = ""
    @State private var responsible = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Text(request.kind.label).font(.headline)
                if let target = request.target {
                    LabeledContent("Marcação", value: "\(target.type.label) às \(Formatters.time.string(from: target.date))")
                }
            }
            if request.kind != .desconsiderar {
                Section("Horário correto") {
                    Picker("Tipo", selection: $type) {
                        ForEach(PunchType.allCases) { type in Text(type.label).tag(type) }
                    }
                    DatePicker("Data e hora", selection: $time, displayedComponents: [.date, .hourAndMinute])
                }
            }
            Section {
                TextField("Justificativa (obrigatória)", text: $justification, axis: .vertical)
                    .lineLimit(2...5)
                TextField("Responsável pelo ajuste", text: $responsible)
            } footer: {
                Text("O ajuste fica vinculado ao registro original, aparece na folha de ponto e fica aguardando a ciência da empregada.")
            }
            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Ajuste")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Salvar", action: save).bold() }
        }
        .onAppear {
            responsible = employers.first?.fullName ?? ""
            if let target = request.target {
                type = target.type
                time = target.date
            } else {
                time = day.date(atMinute: 12 * 60, in: JornadaService.calendar)
            }
        }
    }

    private func save() {
        guard !justification.trimmed.isEmpty else { error = "Escreva a justificativa."; return }
        guard !responsible.trimmed.isEmpty else { error = "Informe o responsável."; return }
        if request.kind != .desconsiderar && time > Date().addingTimeInterval(60) {
            error = "O horário não pode estar no futuro."
            return
        }
        var originalPunch: Punch?
        var originalAdjustment: PunchAdjustment?
        switch request.target {
        case .original(let punch)?: originalPunch = punch
        case .inclusion(let adjustment)?: originalAdjustment = adjustment
        case nil: break
        }
        let adjustment = PunchAdjustment(
            employeeID: employee.id,
            kind: request.kind,
            target: originalPunch,
            targetAdjustment: originalAdjustment,
            type: request.kind == .desconsiderar ? (request.target?.type ?? type) : type,
            newTimestamp: request.kind == .desconsiderar ? nil : time,
            justification: justification.trimmed,
            responsible: responsible.trimmed,
            day: day
        )
        context.insert(adjustment)
        do {
            try context.save()
            context.audit(.ajuste, "\(adjustment.kind.label) em \(day): \(adjustment.summary). Justificativa: \(adjustment.justification).",
                          relatedID: adjustment.id)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
