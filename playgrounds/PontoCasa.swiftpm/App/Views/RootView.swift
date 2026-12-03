import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(ClockMonitor.self) private var clock
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Employer.createdAt) private var employers: [Employer]
    @Query(sort: \Employee.createdAt) private var employees: [Employee]

    @AppStorage(BackupService.resetRequestedKey) private var resetRequested = false

    var body: some View {
        Group {
            if resetRequested {
                // Tira todas as telas do caminho antes de apagar os dados.
                ProgressView("Apagando os dados...")
                    .task { eraseAll() }
            } else if let employee = employees.first, !employers.isEmpty, PinStore.hasPin(for: employee.id) {
                PunchClockView(employee: employee)
            } else if let employee = employees.first, !employers.isEmpty {
                // Dados restaurados de um backup: falta o PIN (não vai no backup).
                NewPinView(employee: employee)
            } else {
                WelcomeView()
            }
        }
        .onAppear {
            clock.onAlert = { [context] message in
                context.audit(.relogio, message, alert: true)
            }
            guard !resetRequested else { return }
            ensurePreliminary()
            BackupService.automaticBackupIfNeeded(context: context)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && !resetRequested {
                ensurePreliminary()
                BackupService.automaticBackupIfNeeded(context: context)
            }
        }
    }

    private func eraseAll() {
        do {
            _ = try BackupService.eraseAll(context: context)
        } catch {
            context.audit(.backup, "Falha ao apagar os dados: \(error.localizedDescription)", alert: true)
        }
        resetRequested = false
    }

    private func ensurePreliminary() {
        if let employee = employees.first, !employers.isEmpty {
            ReportService.ensurePreviousMonthPreliminary(employee: employee, context: context)
        }
    }
}

/// Primeira abertura: explica o app e leva ao cadastro inicial.
struct WelcomeView: View {
    @State private var showSetup = false
    @State private var showRestore = false
    @State private var authError: String?

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            LanternView(size: 110)
            Text("PontoCasa")
                .font(Casa.title(46, weight: .bold))
                .foregroundStyle(Casa.ink)
            Text("Controle de jornada do trabalho doméstico.\nVamos fazer o cadastro inicial do empregador, da empregada e da jornada contratual.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 520)
            Button {
                Task {
                    switch await AdminAuth.authenticate(reason: "Fazer o cadastro inicial do PontoCasa") {
                    case .granted: showSetup = true
                    case .denied(let message): authError = message
                    }
                }
            } label: {
                Text("Começar cadastro")
                    .font(.title3.bold())
                    .frame(maxWidth: 360, minHeight: 56)
            }
            .buttonStyle(.borderedProminent)
            Button {
                Task {
                    switch await AdminAuth.authenticate(reason: "Restaurar os dados de um backup do PontoCasa") {
                    case .granted: showRestore = true
                    case .denied(let message): authError = message
                    }
                }
            } label: {
                Label("Restaurar de um backup", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: 360, minHeight: 44)
            }
            .buttonStyle(.bordered)
            if let authError {
                Text(authError)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }
            Spacer()
            Text("Mantenha ativado \"Ajustes > Geral > Data e Hora > Definir Automaticamente\".")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack(alignment: .bottom) {
                Casa.cream
                TileFooter(height: 140)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showRestore) {
            RestoreView()
        }
        .sheet(isPresented: $showSetup) {
            SetupView()
                .interactiveDismissDisabled()
        }
    }
}

/// Cadastro inicial em uma única tela.
struct SetupView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var employers: [Employer]
    @Query private var employees: [Employee]

    @State private var employer = EmployerDraft()
    @State private var employee = EmployeeDraft()
    @State private var contract = ContractDraft()
    @State private var pin = ""
    @State private var pinConfirmation = ""
    @State private var errors: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                ErrorList(errors: errors)
                EmployerSection(draft: $employer)
                EmployeeSection(draft: $employee)
                PinSection(pin: $pin, confirmation: $pinConfirmation)
                ContractSection(draft: $contract, showEffectiveDate: true)
            }
            .navigationTitle("Cadastro inicial")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar", action: save)
                        .bold()
                }
            }
        }
        .onAppear(perform: loadExisting)
    }

    /// Se o cadastro foi interrompido antes, reaproveita o que já existe.
    private func loadExisting() {
        if let existing = employers.first { employer = EmployerDraft(existing) }
        if let existing = employees.first { employee = EmployeeDraft(existing) }
    }

    private func save() {
        errors = employer.errors + employee.errors
            + PinSection.errors(pin: pin, confirmation: pinConfirmation)
            + contract.errors
        guard errors.isEmpty else { return }

        if let existing = employers.first {
            employer.apply(to: existing)
        } else {
            context.insert(employer.makeModel())
        }

        let employeeModel: Employee
        if let existing = employees.first {
            employee.apply(to: existing)
            employeeModel = existing
        } else {
            employeeModel = employee.makeModel()
            context.insert(employeeModel)
        }

        context.insert(ContractVersion(
            employeeID: employeeModel.id,
            effectiveFrom: contract.effectiveFrom,
            terms: contract.terms
        ))

        do {
            try PinStore.save(pin: pin, for: employeeModel.id)
            try context.save()
            context.audit(.cadastro, "Cadastro inicial concluído para \(employeeModel.fullName).")
            dismiss()
        } catch {
            errors = ["Não foi possível salvar: \(error.localizedDescription)"]
        }
    }
}
