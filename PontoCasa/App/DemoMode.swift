#if DEBUG
import SwiftUI
import SwiftData
import PontoCasaCore

/// Modo de demonstração, só na versão de testes (Debug): abre uma tela específica
/// com dados fictícios em memória, para gerar capturas de tela no simulador.
/// Uso: iniciar o app com os argumentos `-demoScreen ponto` (ou admin, calendario,
/// resumo, fechamento, dia, pdf, pin, registros, backup, manual, limitacoes, restaurar, restaurado).
enum DemoMode {
    static var screen: String? {
        UserDefaults.standard.string(forKey: "demoScreen")
    }

    @MainActor
    static let container: ModelContainer = {
        let schema = Schema([
            Employer.self, Employee.self, ContractVersion.self, Punch.self, AuditEvent.self,
            OccurrenceRecord.self, CustomHoliday.self, PunchAdjustment.self, MonthReport.self,
        ])
        let container = try! ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        seed(container.mainContext)
        return container
    }()

    static var calendar: Calendar { JornadaService.calendar }

    static var previousMonth: (year: Int, month: Int) {
        let date = calendar.date(byAdding: .month, value: -1, to: .now) ?? .now
        return (calendar.component(.year, from: date), calendar.component(.month, from: date))
    }

    /// Um dia útil do mês anterior com ajuste, para a tela de detalhe.
    @MainActor static var adjustedDay: DayKey = DayKey(year: 2000, month: 1, day: 1)

    @MainActor
    private static func seed(_ context: ModelContext) {
        let employer = Employer(fullName: "Carlos Pereira (exemplo)", cpf: "529.982.247-25",
                                address: "Rua das Flores, 123, Apto 45", city: "Santarém", state: "PA")
        context.insert(employer)
        let employee = Employee(fullName: "Maria Aparecida dos Santos", cpf: "111.444.777-35",
                                admissionDate: calendar.date(byAdding: .month, value: -6, to: .now) ?? .now,
                                role: "Empregada doméstica", registration: "001")
        context.insert(employee)
        try? PinStore.save(pin: "2580", for: employee.id)

        let terms = ContractTerms(
            workdays: [.segunda, .terca, .quarta, .quinta, .sexta],
            startMinute: 8 * 60, endMinute: 17 * 60, breakStartMinute: 12 * 60, breakDurationMinutes: 60,
            restDay: .domingo
        )
        context.insert(ContractVersion(employeeID: employee.id, effectiveFrom: employee.admissionDate, terms: terms))

        // Marcações de exemplo: do 1º dia do mês anterior até hoje de manhã.
        let today = DayKey(.now, calendar: calendar)
        let prev = previousMonth
        var day = DayKey(year: prev.year, month: prev.month, day: 1)
        var sequence = 0
        var previousHash = RecordChain.genesisHash
        var forgottenExitPunch: Punch?
        var lateDay: DayKey?

        func add(_ type: PunchType, _ minute: Int, on key: DayKey, flags: [PunchFlag] = []) -> Punch {
            sequence += 1
            let date = key.date(atMinute: minute, in: calendar).addingTimeInterval(Double((minute * 7) % 50))
            let fields = ChainFields(
                id: UUID(), employeeID: employee.id, type: type.rawValue, timestamp: date,
                timeZoneID: calendar.timeZone.identifier, utcOffsetSeconds: calendar.timeZone.secondsFromGMT(for: date),
                deviceID: "SIMULADOR", network: NetworkStatus.wifi.rawValue, createdAt: date,
                sequence: sequence, flags: flags.map(\.rawValue)
            )
            let hash = RecordChain.hash(fields, previousHash: previousHash)
            let punch = Punch(fields: fields, previousHash: previousHash, recordHash: hash)
            previousHash = hash
            context.insert(punch)
            return punch
        }

        var workdayIndex = 0
        while day <= today {
            let weekday = day.weekday(in: calendar)
            let isHoliday = BrazilianHolidays.national(year: day.year, calendar: calendar).contains { $0.day == day }
            if terms.workdays.contains(weekday) && !isHoliday {
                workdayIndex += 1
                let jitter = (day.day * 3) % 7 - 3
                if day == today {
                    _ = add(.entrada, 8 * 60 + 2, on: day)
                    _ = add(.inicioIntervalo, 12 * 60, on: day)
                    _ = add(.fimIntervalo, 13 * 60 + 1, on: day)
                } else if workdayIndex == 4 {
                    // Esqueceu a saída: será incluída por ajuste.
                    _ = add(.entrada, 8 * 60 + jitter, on: day)
                    _ = add(.inicioIntervalo, 12 * 60, on: day)
                    forgottenExitPunch = add(.fimIntervalo, 13 * 60, on: day)
                    adjustedDay = day
                } else if workdayIndex == 7 {
                    // Atraso.
                    _ = add(.entrada, 8 * 60 + 35, on: day)
                    _ = add(.inicioIntervalo, 12 * 60, on: day)
                    _ = add(.fimIntervalo, 13 * 60, on: day)
                    _ = add(.saida, 17 * 60 + 2, on: day)
                    lateDay = day
                } else if workdayIndex == 10 || workdayIndex == 15 {
                    // Horas extras.
                    _ = add(.entrada, 7 * 60 + 58, on: day)
                    _ = add(.inicioIntervalo, 12 * 60, on: day)
                    _ = add(.fimIntervalo, 13 * 60, on: day)
                    _ = add(.saida, 18 * 60 + 30, on: day)
                } else if workdayIndex == 12 {
                    // Folga combinada: sem marcações (ocorrência abaixo).
                    context.insert(OccurrenceRecord(employeeID: employee.id, day: day, kind: .folga, note: "Folga combinada"))
                } else if workdayIndex == 18 {
                    // Intervalo curto.
                    _ = add(.entrada, 8 * 60, on: day)
                    _ = add(.inicioIntervalo, 12 * 60, on: day)
                    _ = add(.fimIntervalo, 12 * 60 + 30, on: day)
                    _ = add(.saida, 17 * 60, on: day)
                } else {
                    _ = add(.entrada, 8 * 60 + jitter, on: day)
                    _ = add(.inicioIntervalo, 12 * 60 + abs(jitter), on: day)
                    _ = add(.fimIntervalo, 13 * 60 + abs(jitter), on: day)
                    _ = add(.saida, 17 * 60 + jitter, on: day)
                }
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        _ = lateDay

        if let punch = forgottenExitPunch {
            let inclusion = PunchAdjustment(
                employeeID: employee.id, kind: .inclusao, target: nil, targetAdjustment: nil, type: .saida,
                newTimestamp: adjustedDay.date(atMinute: 17 * 60, in: calendar),
                justification: "Esqueceu de marcar a saída; saiu às 17h, conforme combinado.",
                responsible: employer.fullName, day: adjustedDay
            )
            inclusion.ackRaw = AcknowledgementStatus.ciente.rawValue
            inclusion.ackAt = punch.timestamp.addingTimeInterval(20 * 3600)
            context.insert(inclusion)
        }

        context.insert(AuditEvent(kind: .cadastro, message: "Cadastro inicial concluído para \(employee.fullName)."))
        try? context.save()

        // Folha preliminar do mês anterior, como o app faz na virada do mês.
        _ = try? ReportService.generate(year: prev.year, month: prev.month, employee: employee, context: context,
                                        status: .preliminar, version: 0, note: "Gerada automaticamente")
    }

    @MainActor
    static var employee: Employee? {
        (try? container.mainContext.fetch(FetchDescriptor<Employee>()))?.first
    }
}

/// Mostra diretamente a tela pedida no modo de demonstração.
struct DemoRootView: View {
    let screen: String
    @Environment(\.modelContext) private var context

    var body: some View {
        if let employee = DemoMode.employee {
            content(employee)
        } else {
            Text("Sem dados de demonstração")
        }
    }

    @ViewBuilder
    private func content(_ employee: Employee) -> some View {
        let prev = DemoMode.previousMonth
        switch screen {
        case "admin":
            MainShell(employee: employee, initial: .ajustes, unlocked: true)
        case "relatorios":
            MainShell(employee: employee, initial: .relatorios, unlocked: true)
        case "historico":
            MainShell(employee: employee, initial: .historico, unlocked: true)
        case "calendario":
            NavigationStack { CalendarView(employee: employee, year: prev.year, month: prev.month) }
        case "resumo":
            NavigationStack { MonthSummaryView(employee: employee, year: prev.year, month: prev.month) }
        case "fechamento":
            NavigationStack { MonthCloseView(employee: employee, year: prev.year, month: prev.month) }
        case "dia":
            NavigationStack { DayAdjustView(employee: employee, day: DemoMode.adjustedDay) }
        case "pdf":
            DemoPDFView(employee: employee, year: prev.year, month: prev.month)
        case "pin":
            PinPadView(employee: employee, type: .saida) {} onCancel: {}
        case "registros":
            EmployeeRecordsView(employee: employee)
        case "backup":
            NavigationStack { BackupView() }
        case "manual":
            NavigationStack { DemoManualView() }
        case "limitacoes":
            NavigationStack { LimitationsView() }
        case "restaurar":
            DemoRestorePreview()
        case "avisos":
            DemoRemindersView()
        case "restaurado":
            DemoRestoredView(year: prev.year, month: prev.month)
        default:
            MainShell(employee: employee)
        }
    }
}

/// Exemplos dos avisos da tela de ponto (para a captura).
struct DemoRemindersView: View {
    var body: some View {
        let calendar = JornadaService.calendar
        let today = DayKey(.now, calendar: calendar)
        VStack(spacing: 20) {
            ReminderBanner(reminder: Reminder(kind: .breakStart, scheduled: today.date(atMinute: 12 * 60, in: calendar), minutesLeft: 5, id: "a"))
            ReminderBanner(reminder: Reminder(kind: .end, scheduled: today.date(atMinute: 17 * 60, in: calendar), minutesLeft: 10, id: "b"))
            ReminderBanner(reminder: Reminder(kind: .end, scheduled: today.date(atMinute: 17 * 60, in: calendar), minutesLeft: 0, id: "c"))
            NavigationStack { ReminderSettingsView() }
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}

/// Manual com todos os tópicos abertos (para a captura).
struct DemoManualView: View {
    var body: some View {
        List {
            Section("Para a empregada") {
                ForEach(ManualContent.employee) { topic in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(topic.title, systemImage: topic.icon).font(.headline)
                        ForEach(topic.paragraphs, id: \.self) { Text(LocalizedStringKey($0)).font(.callout) }
                    }
                }
            }
            Section("Para o empregador") {
                ForEach(ManualContent.employer.prefix(2)) { topic in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(topic.title, systemImage: topic.icon).font(.headline)
                        ForEach(topic.paragraphs, id: \.self) { Text(LocalizedStringKey($0)).font(.callout) }
                    }
                }
            }
        }
        .navigationTitle("Manual de uso")
    }
}

/// Gera um backup dos dados de exemplo, lê de volta e mostra a tela de restauração.
struct DemoRestorePreview: View {
    @Environment(\.modelContext) private var context
    @State private var loaded: (file: BackupFile, problems: [BackupProblem])?
    @State private var failure: String?

    var body: some View {
        Group {
            if let loaded {
                RestoreView(preloaded: loaded)
            } else {
                Text(failure ?? "Gerando backup...")
            }
        }
        .onAppear {
            do {
                let url = try BackupService.writeBackup(context: context)
                loaded = try BackupService.read(url: url)
                if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                    try? FileManager.default.removeItem(at: docs.appendingPathComponent("backup-demo.json"))
                    try? FileManager.default.copyItem(at: url, to: docs.appendingPathComponent("backup-demo.json"))
                }
            } catch {
                failure = "Falha: \(error.localizedDescription)"
            }
        }
    }
}

/// Restaura o backup dos dados de exemplo num banco vazio e mostra o resumo do mês
/// calculado a partir dos dados restaurados (deve ser igual ao original).
struct DemoRestoredView: View {
    let year: Int
    let month: Int
    @Environment(\.modelContext) private var context
    @State private var restored: ModelContainer?
    @State private var failure: String?

    var body: some View {
        Group {
            if let restored, let employee = (try? restored.mainContext.fetch(FetchDescriptor<Employee>()))?.first {
                NavigationStack {
                    List {
                        Section("Banco restaurado") {
                            let integrity = PunchRecorder.verifyIntegrity(in: restored.mainContext)
                            Label("\(integrity.count) marcações, \(integrity.issues.count) inconsistências",
                                  systemImage: integrity.issues.isEmpty ? "checkmark.seal.fill" : "xmark.octagon.fill")
                            let original = JornadaService.month(year: year, month: month, employee: employee, context: context)
                            let copy = JornadaService.month(year: year, month: month, employee: employee, context: restored.mainContext)
                            LabeledContent("Trabalhadas (original)", value: TimeText.duration(minutes: original.workedMinutes))
                            LabeledContent("Trabalhadas (restaurado)", value: TimeText.duration(minutes: copy.workedMinutes))
                            LabeledContent("Ajustes restaurados", value: "\(JornadaService.adjustments(for: employee.id, in: restored.mainContext).count)")
                            LabeledContent("Folhas restauradas", value: "\((try? restored.mainContext.fetchCount(FetchDescriptor<MonthReport>())) ?? 0)")
                            LabeledContent("PIN no aparelho", value: PinStore.hasPin(for: employee.id) ? "sim" : "não")
                        }
                        Section("Auditoria do banco restaurado") {
                            ForEach(((try? restored.mainContext.fetch(FetchDescriptor<AuditEvent>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []).prefix(4)) { event in
                                Text(event.message).font(.callout)
                            }
                        }
                    }
                    .navigationTitle("Teste de restauração")
                }
            } else {
                Text(failure ?? "Restaurando...")
            }
        }
        .onAppear {
            do {
                let url = try BackupService.writeBackup(context: context)
                let file = try BackupService.read(url: url).file
                let schema = Schema([
                    Employer.self, Employee.self, ContractVersion.self, Punch.self, AuditEvent.self,
                    OccurrenceRecord.self, CustomHoliday.self, PunchAdjustment.self, MonthReport.self,
                ])
                let container = try ModelContainer(for: schema, configurations: ModelConfiguration("restaurado", schema: schema, isStoredInMemoryOnly: true))
                try BackupService.restore(file, context: container.mainContext)
                restored = container
            } catch {
                failure = "Falha na restauração: \(error.localizedDescription)"
            }
        }
    }
}

/// Mostra a folha do mês anterior e grava uma cópia em Documentos (para o CI copiar).
struct DemoPDFView: View {
    let employee: Employee
    let year: Int
    let month: Int
    @Environment(\.modelContext) private var context
    @State private var data: Data?

    var body: some View {
        Group {
            if let data {
                PDFKitView(data: data)
            } else {
                ProgressView()
            }
        }
        .onAppear {
            let report = ReportService.reports(for: employee.id, year: year, month: month, in: context).last
            data = report?.pdfData
            if let data, let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? data.write(to: docs.appendingPathComponent("folha-demo.pdf"))
                try? report?.csv.write(to: docs.appendingPathComponent("folha-demo.csv"), atomically: true, encoding: .utf8)
            }
        }
    }
}
#endif
