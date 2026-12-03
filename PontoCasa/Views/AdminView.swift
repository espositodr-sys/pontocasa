import SwiftUI
import SwiftData
import PontoCasaCore

/// Área administrativa (protegida por Face ID, Touch ID ou código do aparelho).
struct AdminView: View {
    let employee: Employee

    @Environment(\.dismiss) private var dismiss
    @Environment(ClockMonitor.self) private var clock
    @Query(filter: #Predicate<AuditEvent> { $0.isAlert == true }, sort: \AuditEvent.date, order: .reverse)
    private var alerts: [AuditEvent]

    var body: some View {
        NavigationStack {
            List {
                Section("Cadastro") {
                    NavigationLink("Empregador") { EmployerEditView() }
                    NavigationLink("Empregada") { EmployeeEditView(employee: employee) }
                    NavigationLink("Alterar PIN da empregada") { PinChangeView(employee: employee) }
                    NavigationLink("Jornada contratual") { ContractListView(employee: employee) }
                }

                Section("Tela de ponto") {
                    NavigationLink {
                        ReminderSettingsView()
                    } label: {
                        Label("Avisos de horário (intervalo e saída)", systemImage: "bell.badge")
                    }
                }

                Section("Apuração") {
                    NavigationLink("Calendário e ajustes de marcação") { CalendarView(employee: employee) }
                    NavigationLink("Resumo do mês (horas, extras e faltas)") { MonthSummaryView(employee: employee) }
                    NavigationLink("Fechamento e folha de ponto (PDF)") { MonthCloseView(employee: employee) }
                    NavigationLink("Ciência da empregada nos ajustes") { AcknowledgementView(employee: employee) }
                    NavigationLink("Ocorrências (férias, folgas, faltas, atestados)") { OccurrenceListView(employee: employee) }
                    NavigationLink("Feriados estaduais e municipais") { HolidayListView() }
                }

                Section("Registros") {
                    NavigationLink("Histórico de marcações") { PunchHistoryView() }
                    NavigationLink("Verificar integridade") { IntegrityView() }
                    NavigationLink {
                        AuditLogView()
                    } label: {
                        HStack {
                            Text("Histórico de auditoria e alertas")
                            Spacer()
                            if !alerts.isEmpty {
                                Text("\(alerts.count)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.red)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                Section("Relógio do aparelho") {
                    if let offset = clock.internetOffset {
                        LabeledContent("Diferença para a hora da internet", value: ClockIntegrity.describe(offset))
                    } else {
                        Text("Hora da internet ainda não conferida (sem conexão?).")
                            .foregroundStyle(.secondary)
                    }
                    if let check = clock.lastInternetCheck {
                        LabeledContent("Última conferência", value: Formatters.dateTime.string(from: check))
                    }
                    if clock.clockChangeDetected || clock.lastAlertMessage != nil {
                        Button("Já conferi o relógio: limpar aviso da tela principal") {
                            clock.acknowledge()
                        }
                    }
                }

                Section("Segurança dos dados e ajuda") {
                    NavigationLink {
                        BackupView()
                    } label: {
                        HStack {
                            Label("Backup e restauração", systemImage: "externaldrive")
                            Spacer()
                            if BackupService.isExportOverdue {
                                Text("Fazer backup")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.orange)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    NavigationLink {
                        ManualView()
                    } label: {
                        Label("Manual de uso", systemImage: "book")
                    }
                    NavigationLink {
                        LimitationsView()
                    } label: {
                        Label("Limitações e cuidados", systemImage: "exclamationmark.shield")
                    }
                }

                Section("Orientações") {
                    GuidanceRow(icon: "clock", text: "Mantenha ativado Ajustes > Geral > Data e Hora > Definir Automaticamente.")
                    GuidanceRow(icon: "lock.ipad", text: "Para deixar o iPad só no PontoCasa, use Ajustes > Acessibilidade > Acesso Guiado e toque três vezes no botão lateral com o app aberto.")
                    GuidanceRow(icon: "bolt.fill", text: "Deixe o iPad na tomada: a tela fica sempre ligada enquanto o PontoCasa está aberto.")
                    GuidanceRow(icon: "hand.raised.fill", text: "Nenhuma marcação pode ser apagada ou alterada pelo app. Correções são feitas por ajustes justificados no Calendário, mantendo o registro original.")
                    LabeledContent("Aparelho", value: DeviceInfo.description)
                }
            }
            .navigationTitle("Administração")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }
}

struct GuidanceRow: View {
    let icon: String
    let text: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.callout)
    }
}

// MARK: - Cadastro

struct EmployerEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var employers: [Employer]
    @State private var draft = EmployerDraft()
    @State private var errors: [String] = []

    var body: some View {
        Form {
            ErrorList(errors: errors)
            EmployerSection(draft: $draft)
        }
        .navigationTitle("Empregador")
        .toolbar {
            Button("Salvar") {
                errors = draft.errors
                guard errors.isEmpty, let employer = employers.first else { return }
                draft.apply(to: employer)
                try? context.save()
                context.audit(.cadastro, "Dados do empregador atualizados.")
                dismiss()
            }
        }
        .onAppear {
            if let employer = employers.first { draft = EmployerDraft(employer) }
        }
    }
}

struct EmployeeEditView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft = EmployeeDraft()
    @State private var errors: [String] = []

    var body: some View {
        Form {
            ErrorList(errors: errors)
            EmployeeSection(draft: $draft)
        }
        .navigationTitle("Empregada")
        .toolbar {
            Button("Salvar") {
                errors = draft.errors
                guard errors.isEmpty else { return }
                draft.apply(to: employee)
                try? context.save()
                context.audit(.cadastro, "Dados da empregada atualizados.")
                dismiss()
            }
        }
        .onAppear { draft = EmployeeDraft(employee) }
    }
}

struct PinChangeView: View {
    let employee: Employee
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var confirmation = ""
    @State private var errors: [String] = []

    var body: some View {
        Form {
            ErrorList(errors: errors)
            PinSection(pin: $pin, confirmation: $confirmation, title: "Novo PIN")
        }
        .navigationTitle("Alterar PIN")
        .toolbar {
            Button("Salvar") {
                errors = PinSection.errors(pin: pin, confirmation: confirmation)
                guard errors.isEmpty else { return }
                do {
                    try PinStore.save(pin: pin, for: employee.id)
                    context.audit(.pin, "PIN da empregada alterado.")
                    dismiss()
                } catch {
                    errors = ["Não foi possível salvar o PIN: \(error.localizedDescription)"]
                }
            }
        }
    }
}

struct ContractListView: View {
    let employee: Employee
    @Query(sort: \ContractVersion.effectiveFrom, order: .reverse) private var versions: [ContractVersion]

    private var mine: [ContractVersion] {
        versions.filter { $0.employeeID == employee.id }
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ContractNewVersionView(employee: employee, base: mine.first)
                } label: {
                    Label("Nova versão da jornada", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text("Alterar a jornada cria uma nova versão com data de início de vigência. As versões anteriores ficam guardadas.")
            }
            Section("Versões") {
                ForEach(mine) { version in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Vigente a partir de \(Formatters.dayMonth.string(from: version.effectiveFrom))")
                            .font(.headline)
                        Text(version.summary)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        let agreements = [
                            version.hasCompensationAgreement ? "acordo de compensação" : nil,
                            version.hasHourBankAgreement ? "banco de horas" : nil,
                            version.hasBreakReductionAgreement ? "intervalo reduzido" : nil,
                        ].compactMap { $0 }
                        if !agreements.isEmpty {
                            Text("Acordos: " + agreements.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Jornada contratual")
    }
}

struct ContractNewVersionView: View {
    let employee: Employee
    let base: ContractVersion?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ContractDraft()
    @State private var errors: [String] = []
    @State private var loaded = false

    var body: some View {
        Form {
            ErrorList(errors: errors)
            ContractSection(draft: $draft, showEffectiveDate: true)
        }
        .navigationTitle("Nova versão")
        .toolbar {
            Button("Salvar") {
                errors = draft.errors
                guard errors.isEmpty else { return }
                let version = ContractVersion(employeeID: employee.id, effectiveFrom: draft.effectiveFrom, terms: draft.terms)
                context.insert(version)
                try? context.save()
                context.audit(
                    .contrato,
                    "Nova versão da jornada a partir de \(Formatters.dayMonth.string(from: version.effectiveFrom)): \(version.summary).",
                    relatedID: version.id
                )
                dismiss()
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let base { draft = ContractDraft(base) }
        }
    }
}

// MARK: - Registros

struct PunchHistoryView: View {
    @Query(sort: \Punch.timestamp, order: .reverse) private var punches: [Punch]

    private var grouped: [(day: Date, punches: [Punch])] {
        let calendar = Calendar.current
        let dict = Dictionary(grouping: punches) { calendar.startOfDay(for: $0.timestamp) }
        return dict.keys.sorted(by: >).map { day in
            (day, dict[day]!.sorted { $0.timestamp < $1.timestamp })
        }
    }

    var body: some View {
        List {
            if punches.isEmpty {
                Text("Nenhuma marcação registrada.")
                    .foregroundStyle(.secondary)
            }
            ForEach(grouped, id: \.day) { group in
                Section(Formatters.dayMonth.string(from: group.day).capitalizedFirst) {
                    ForEach(group.punches) { punch in
                        PunchRow(punch: punch)
                    }
                }
            }
        }
        .navigationTitle("Histórico")
    }
}

struct PunchRow: View {
    let punch: Punch

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: Theme.icon(for: punch.type))
                    .foregroundStyle(Theme.accent(for: punch.type))
                Text(punch.type.label)
                    .font(.headline)
                Spacer()
                Text(Formatters.time(punch.timestamp, in: punch.localTimeZone))
                    .monospacedDigit()
                    .font(.headline)
            }
            Text("Nº \(punch.sequence) · \(punch.network.label) · fuso \(punch.timeZoneID)")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(punch.flags, id: \.self) { flag in
                Label(flag.label, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}

struct IntegrityView: View {
    @Environment(\.modelContext) private var context
    @State private var result: (count: Int, issues: [ChainIssue])?

    var body: some View {
        List {
            Section {
                Text("Cada marcação guarda um código (hash) calculado a partir dela e da marcação anterior. Se algum registro for alterado, apagado ou inserido por fora do app, a verificação aponta o problema.")
                    .font(.callout)
            }
            Section {
                Button("Verificar agora") { run() }
            }
            if let result {
                Section("Resultado") {
                    if result.issues.isEmpty {
                        Label("\(result.count) marcações verificadas. Nenhuma inconsistência.", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    } else {
                        ForEach(Array(result.issues.enumerated()), id: \.offset) { item in
                            Label(item.element.description, systemImage: "xmark.octagon.fill")
                                .foregroundStyle(.red)
                        }
                    }
                }
            }
        }
        .navigationTitle("Integridade")
    }

    private func run() {
        let r = PunchRecorder.verifyIntegrity(in: context)
        result = r
        if r.issues.isEmpty {
            context.audit(.integridade, "Verificação de integridade: \(r.count) marcações íntegras.")
        } else {
            context.audit(.integridade, "Verificação de integridade encontrou \(r.issues.count) problema(s).", alert: true)
        }
    }
}

struct AuditLogView: View {
    @Query(sort: \AuditEvent.date, order: .reverse) private var events: [AuditEvent]

    var body: some View {
        List(events) { event in
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    if event.isAlert {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    Text(event.kind.label).font(.headline)
                    Spacer()
                    Text(Formatters.dateTime.string(from: event.date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(event.message).font(.callout)
            }
            .padding(.vertical, 2)
        }
        .overlay {
            if events.isEmpty {
                Text("Nenhum evento registrado.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Auditoria")
    }
}
