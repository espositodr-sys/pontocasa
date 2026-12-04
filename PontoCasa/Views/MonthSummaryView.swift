import SwiftUI
import SwiftData
import PontoCasaCore

extension DayStatus {
    var color: Color {
        switch self {
        case .complete: return .green
        case .ongoing: return .blue
        case .incomplete: return .orange
        case .noRecord: return .orange
        case .unjustifiedAbsence: return .red
        case .occurrence: return .purple
        case .off, .future: return .gray
        }
    }
}

enum MonthText {
    static func title(year: Int, month: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "MMMM 'de' yyyy"
        let date = DayKey(year: year, month: month, day: 1).startDate(in: JornadaService.calendar)
        return f.string(from: date).capitalizedFirst
    }
}

/// Resumo de horas do mês: totais, semanas e cada dia.
struct MonthSummaryView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var month = Calendar.current.component(.month, from: .now)
    @State private var summary: MonthSummary?

    init(employee: Employee, year: Int? = nil, month: Int? = nil) {
        self.employee = employee
        let now = Date()
        _year = State(initialValue: year ?? Calendar.current.component(.year, from: now))
        _month = State(initialValue: month ?? Calendar.current.component(.month, from: now))
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Mês anterior")
                    Spacer()
                    Text(MonthText.title(year: year, month: month))
                        .font(.headline)
                    Spacer()
                    Button { shift(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Próximo mês")
                }
                .buttonStyle(.borderless)
            }

            if let summary {
                totals(summary)
                if !summary.weeks.isEmpty {
                    Section("Semanas (segunda a domingo)") {
                        ForEach(summary.weeks, id: \.firstDay) { week in
                            HStack {
                                Text("\(week.firstDay.shortText) a \(week.lastDay.shortText)")
                                Spacer()
                                Text(TimeText.duration(minutes: week.regularCreditedMinutes))
                                    .monospacedDigit()
                                if week.weeklyExtraMinutes > 0 {
                                    Text("+\(TimeText.duration(minutes: week.weeklyExtraMinutes)) acima de 44h")
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
                Section("Dias") {
                    ForEach(summary.days, id: \.day) { day in
                        NavigationLink {
                            DayDetailView(day: day)
                        } label: {
                            DayRow(day: day)
                        }
                    }
                }
                Section {
                    Text("Valores calculados automaticamente a partir das marcações. Não substituem a conferência da contabilidade.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Resumo do mês")
        .onAppear(perform: reload)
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

    @ViewBuilder
    private func totals(_ s: MonthSummary) -> some View {
        Section("Totais do mês") {
            TotalRow("Horas previstas", s.expectedMinutes)
            TotalRow("Horas trabalhadas", s.workedMinutes)
            if s.nightMinutes > 0 {
                TotalRow("Horas noturnas (22h–5h)", s.nightMinutes)
                TotalRow("Acréscimo da hora noturna reduzida", s.nightReductionMinutes)
            }
            TotalRow("Excedentes diários", s.dailyExcessMinutes)
            if s.weeklyExtraMinutes > 0 {
                TotalRow("Excedentes semanais (acima de 44h)", s.weeklyExtraMinutes)
            }
            TotalRow("Horas não trabalhadas (atrasos e saídas)", s.deficitMinutes)
            if s.restOrHolidayMinutes > 0 {
                TotalRow("Trabalho em domingo ou feriado", s.restOrHolidayMinutes)
            }
            if s.suppressedBreakMinutes > 0 {
                TotalRow("Intervalo não usufruído", s.suppressedBreakMinutes)
            }
        }
        Section {
            TotalRow("Horas excedentes registradas", s.registeredExcessMinutes)
            if s.hasCompensationRegime {
                TotalRow("Compensadas no mês", s.compensatedMinutes)
                TotalRow("Banco de horas (compensar em até 1 ano)", s.hourBankMinutes)
            }
            TotalRow("Horas extras devidas (adicional de 50%)", s.overtimeDueMinutes, bold: true)
        } header: {
            Text("Horas extras")
        } footer: {
            Text(s.hasCompensationRegime
                 ? "Com acordo de compensação: das primeiras 40 horas excedentes do mês são descontadas as horas não trabalhadas; o que passar de 40 horas vai para o banco de horas (LC 150, art. 2º, §5º)."
                 : "Sem acordo de compensação, todas as horas excedentes são devidas como extras.")
        }
        Section("Faltas e pendências") {
            LabeledContent("Dias com marcação faltando", value: "\(s.incompleteDays)")
            LabeledContent("Dias previstos sem registro", value: "\(s.pendingDays)")
            LabeledContent("Faltas justificadas e atestados", value: "\(s.justifiedAbsenceDays)")
            LabeledContent("Faltas injustificadas", value: "\(s.unjustifiedAbsenceDays)")
            LabeledContent("Feriados trabalhados", value: "\(s.holidaysWorked)")
            ForEach(OccurrenceKind.allCases.filter { (s.occurrenceCounts[$0] ?? 0) > 0 }, id: \.self) { kind in
                LabeledContent(kind.label, value: "\(s.occurrenceCounts[kind] ?? 0) dia(s)")
            }
        }
    }
}

struct TotalRow: View {
    let title: String
    let minutes: Int
    var bold = false

    init(_ title: String, _ minutes: Int, bold: Bool = false) {
        self.title = title
        self.minutes = minutes
        self.bold = bold
    }

    var body: some View {
        LabeledContent(title) {
            Text(TimeText.duration(minutes: minutes))
                .monospacedDigit()
                .fontWeight(bold ? .bold : .regular)
        }
    }
}

struct DayRow: View {
    let day: DaySummary

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(day.status.color)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(day.weekday.shortName), \(day.day.shortText)")
                    .font(.body.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if day.workedMinutes > 0 {
                    Text(TimeText.duration(minutes: day.workedMinutes))
                        .monospacedDigit()
                }
                if day.excessMinutes > 0 {
                    Text("+\(TimeText.duration(minutes: day.excessMinutes))")
                        .font(.caption).foregroundStyle(.green)
                } else if day.deficitMinutes > 0 {
                    Text("-\(TimeText.duration(minutes: day.deficitMinutes))")
                        .font(.caption).foregroundStyle(.red)
                }
                if !day.issues.isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        if let holiday = day.holiday { return holiday.name }
        if let occurrence = day.occurrence { return occurrence.kind.label }
        if day.isRestDay && day.workedMinutes == 0 { return "Descanso semanal" }
        return day.status.label
    }
}

struct DayDetailView: View {
    let day: DaySummary

    var body: some View {
        List {
            Section {
                LabeledContent("Situação", value: day.status.label)
                if let holiday = day.holiday {
                    LabeledContent("Feriado", value: "\(holiday.name) (\(holiday.scope.label.lowercased()))")
                }
                if let occurrence = day.occurrence {
                    LabeledContent("Ocorrência", value: occurrence.kind.label)
                    if !occurrence.note.isEmpty { Text(occurrence.note).font(.callout) }
                }
                if day.isRestDay { LabeledContent("Dia", value: "Descanso semanal") }
            }
            Section("Marcações") {
                if day.journeys.isEmpty {
                    Text("Nenhuma marcação.").foregroundStyle(.secondary)
                }
                ForEach(Array(day.journeys.enumerated()), id: \.offset) { _, journey in
                    ForEach(Array(journey.events.enumerated()), id: \.offset) { _, event in
                        HStack {
                            Image(systemName: Theme.icon(for: event.type))
                                .foregroundStyle(Theme.accent(for: event.type))
                            Text(event.type.label)
                            Spacer()
                            Text(Formatters.dateTime.string(from: event.date))
                                .monospacedDigit()
                                .font(.callout)
                        }
                    }
                }
            }
            Section("Horas") {
                TotalRow("Previstas", day.expectedMinutes)
                TotalRow("Trabalhadas", day.workedMinutes)
                TotalRow("Intervalo", day.breakMinutes)
                if day.nightMinutes > 0 {
                    TotalRow("Noturnas (22h–5h)", day.nightMinutes)
                    TotalRow("Acréscimo hora noturna", day.nightReductionMinutes)
                }
                if day.excessMinutes > 0 { TotalRow("Excedentes", day.excessMinutes) }
                if day.deficitMinutes > 0 { TotalRow("Não trabalhadas", day.deficitMinutes) }
                if day.lateMinutes > 0 { TotalRow("Atraso na entrada", day.lateMinutes) }
                if day.earlyLeaveMinutes > 0 { TotalRow("Saída antecipada", day.earlyLeaveMinutes) }
                if day.restOrHolidayMinutes > 0 { TotalRow("Em domingo/feriado", day.restOrHolidayMinutes) }
                if day.unjustifiedAbsenceMinutes > 0 { TotalRow("Falta injustificada", day.unjustifiedAbsenceMinutes) }
            }
            if !day.issues.isEmpty {
                Section("Alertas") {
                    ForEach(Array(day.issues.enumerated()), id: \.offset) { _, issue in
                        Label(issue.label, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .navigationTitle("\(day.weekday.name), \(day.day.shortText)")
    }
}

extension DayKey {
    /// "07/12"
    var shortText: String { String(format: "%02d/%02d", day, month) }
}
