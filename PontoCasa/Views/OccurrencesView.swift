import SwiftUI
import SwiftData
import PontoCasaCore

/// Registro administrativo de férias, folgas, faltas, atestados etc.
struct OccurrenceListView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @Query(sort: \OccurrenceRecord.createdAt, order: .reverse) private var records: [OccurrenceRecord]
    @State private var cancelling: OccurrenceRecord?
    @State private var cancelReason = ""

    private var mine: [OccurrenceRecord] {
        records
            .filter { $0.employeeID == employee.id }
            .sorted { $0.dayKey > $1.dayKey }
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    OccurrenceFormView(employee: employee)
                } label: {
                    Label("Nova ocorrência", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text("Dias sem marcação nunca viram falta automaticamente: use esta tela para registrar o que aconteceu. Lançamentos errados são cancelados com justificativa, sem apagar o histórico.")
            }
            Section("Ocorrências") {
                if mine.isEmpty {
                    Text("Nenhuma ocorrência registrada.").foregroundStyle(.secondary)
                }
                ForEach(mine) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(record.kind.label).font(.headline)
                                .strikethrough(record.isCancelled)
                            Spacer()
                            Text(record.dayKey.description).monospacedDigit()
                        }
                        if !record.note.isEmpty {
                            Text(record.note).font(.callout).foregroundStyle(.secondary)
                        }
                        if record.isCancelled {
                            Text("Cancelada: \(record.cancelReason)")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                    .swipeActions {
                        if !record.isCancelled {
                            Button("Cancelar", role: .destructive) {
                                cancelReason = ""
                                cancelling = record
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Ocorrências")
        .alert("Cancelar ocorrência", isPresented: Binding(
            get: { cancelling != nil }, set: { if !$0 { cancelling = nil } }
        )) {
            TextField("Motivo do cancelamento", text: $cancelReason)
            Button("Cancelar ocorrência", role: .destructive) {
                guard let record = cancelling, !cancelReason.trimmed.isEmpty else { return }
                record.isCancelled = true
                record.cancelledAt = .now
                record.cancelReason = cancelReason.trimmed
                try? context.save()
                context.audit(
                    .ocorrencia,
                    "Ocorrência \(record.kind.label) de \(record.dayKey) cancelada: \(record.cancelReason).",
                    relatedID: record.id
                )
                cancelling = nil
            }
            Button("Voltar", role: .cancel) { cancelling = nil }
        } message: {
            Text("Informe o motivo. A ocorrência continua no histórico, marcada como cancelada.")
        }
    }
}

struct OccurrenceFormView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind: OccurrenceKind = .folga
    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var note = ""
    @State private var error: String?

    private var needsNote: Bool {
        [.faltaJustificada, .atestadoMedico, .licenca, .afastamento, .esquecimentoDeMarcacao].contains(kind)
    }

    var body: some View {
        Form {
            Section {
                Picker("Tipo", selection: $kind) {
                    ForEach(OccurrenceKind.allCases, id: \.self) { kind in
                        Text(kind.label).tag(kind)
                    }
                }
                DatePicker("De", selection: $startDate, displayedComponents: .date)
                DatePicker("Até", selection: $endDate, in: startDate..., displayedComponents: .date)
                TextField(needsNote ? "Justificativa (obrigatória)" : "Observação (opcional)", text: $note, axis: .vertical)
            } footer: {
                Text(footer)
            }
            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Nova ocorrência")
        .toolbar {
            Button("Salvar", action: save)
        }
        .onChange(of: startDate) { _, newValue in
            if endDate < newValue { endDate = newValue }
        }
    }

    private var footer: String {
        switch kind {
        case .faltaInjustificada:
            return "Só registre falta injustificada depois de conversar com a empregada. As horas previstas do dia entram como não trabalhadas."
        case .esquecimentoDeMarcacao:
            return "Registra que houve esquecimento. A correção do horário será feita pela tela de ajustes (próximo passo), com ciência da empregada."
        default:
            return "As horas previstas destes dias deixam de ser cobradas."
        }
    }

    private func save() {
        if needsNote && note.trimmed.isEmpty {
            error = "Escreva a justificativa."
            return
        }
        let cal = JornadaService.calendar
        var day = DayKey(startDate, calendar: cal)
        let last = DayKey(endDate, calendar: cal)
        guard cal.dateComponents([.day], from: day.startDate(in: cal), to: last.startDate(in: cal)).day ?? 0 <= 366 else {
            error = "Período longo demais."
            return
        }
        var count = 0
        while day <= last {
            context.insert(OccurrenceRecord(employeeID: employee.id, day: day, kind: kind, note: note.trimmed))
            count += 1
            day = day.adding(days: 1, calendar: cal)
        }
        try? context.save()
        let period = count == 1 ? DayKey(startDate, calendar: cal).description : "\(DayKey(startDate, calendar: cal)) a \(last)"
        context.audit(.ocorrencia, "\(kind.label) registrada: \(period).")
        dismiss()
    }
}

/// Feriados nacionais (automáticos) e estaduais/municipais (cadastrados).
struct HolidayListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CustomHoliday.createdAt) private var custom: [CustomHoliday]
    @State private var year = Calendar.current.component(.year, from: .now)

    var body: some View {
        List {
            Section {
                Stepper("Ano: \(String(year))", value: $year, in: 2020...2100)
            }
            Section {
                NavigationLink {
                    HolidayFormView()
                } label: {
                    Label("Cadastrar feriado estadual ou municipal", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text("Cadastre os feriados do seu estado e da sua cidade, inclusive Carnaval e Corpus Christi quando forem feriado no seu município.")
            }
            Section("Estaduais e municipais") {
                let list = custom.compactMap { item in item.holiday(forYear: year).map { (item, $0) } }
                if list.isEmpty {
                    Text("Nenhum cadastrado para \(String(year)).").foregroundStyle(.secondary)
                }
                ForEach(list, id: \.0.id) { item, holiday in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(holiday.name)
                            Text("\(holiday.scope.label)\(item.repeatsYearly ? " · todo ano" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(holiday.day.description).monospacedDigit()
                    }
                    .swipeActions {
                        Button("Remover", role: .destructive) {
                            context.audit(.feriado, "Feriado removido: \(item.name) (\(holiday.day)).")
                            context.delete(item)
                            try? context.save()
                        }
                    }
                }
            }
            Section("Nacionais (automáticos)") {
                ForEach(BrazilianHolidays.national(year: year, calendar: JornadaService.calendar), id: \.day) { holiday in
                    HStack {
                        Text(holiday.name)
                        Spacer()
                        Text(holiday.day.description).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Feriados")
    }
}

struct HolidayFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var name = ""
    @State private var scope: HolidayScope = .municipal
    @State private var repeatsYearly = true

    var body: some View {
        Form {
            DatePicker("Data", selection: $date, displayedComponents: .date)
            TextField("Nome do feriado", text: $name)
            Picker("Abrangência", selection: $scope) {
                Text(HolidayScope.estadual.label).tag(HolidayScope.estadual)
                Text(HolidayScope.municipal.label).tag(HolidayScope.municipal)
            }
            Toggle("Repete todo ano nesta data", isOn: $repeatsYearly)
        }
        .navigationTitle("Novo feriado")
        .toolbar {
            Button("Salvar") {
                guard !name.trimmed.isEmpty else { return }
                let day = DayKey(date, calendar: JornadaService.calendar)
                context.insert(CustomHoliday(day: day, name: name.trimmed, scope: scope, repeatsYearly: repeatsYearly))
                try? context.save()
                context.audit(.feriado, "Feriado \(scope.label.lowercased()) cadastrado: \(name.trimmed) (\(day)).")
                dismiss()
            }
            .disabled(name.trimmed.isEmpty)
        }
    }
}
