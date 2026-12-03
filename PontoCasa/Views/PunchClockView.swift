import SwiftUI
import SwiftData
import AudioToolbox
import PontoCasaCore

/// Tela principal, pensada para um iPad fixo na casa.
struct PunchClockView: View {
    let employee: Employee

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(NetworkMonitor.self) private var network
    @Environment(ClockMonitor.self) private var clock

    @Query private var recent: [Punch]

    @State private var pendingType: PunchType?
    @State private var confirmation: Punch?
    @State private var showAdmin = false
    @State private var authError: String?
    @State private var saveError: String?
    @State private var askRecordsPin = false
    @State private var showRecords = false
    @State private var now = Date()
    @State private var playedReminders: Set<String> = []
    @State private var earlyReturnMinutes: Int?

    @AppStorage(ReminderPreferences.enabledKey) private var remindersOn = true
    @AppStorage(ReminderPreferences.soundKey) private var soundOn = true
    @AppStorage(ReminderPreferences.breakLeadKey) private var breakLead = 5
    @AppStorage(ReminderPreferences.endLeadKey) private var endLead = 10

    init(employee: Employee) {
        self.employee = employee
        let since = Date().addingTimeInterval(-36 * 3600)
        _recent = Query(filter: #Predicate<Punch> { $0.timestamp >= since }, sort: \Punch.timestamp)
    }

    /// Marcações das últimas 30 horas, em ordem cronológica.
    private var window: [Punch] {
        let since = Date().addingTimeInterval(-30 * 3600)
        return recent.filter { $0.timestamp >= since }
    }

    private var todayPunches: [Punch] {
        let calendar = Calendar.current
        let journey = PunchSequence.openJourney(window.map(\.type))
        // Mostra a jornada em aberto (mesmo que tenha começado ontem) ou, se já
        // encerrada, as marcações de hoje.
        if !journey.isEmpty {
            return Array(window.suffix(journey.count))
        }
        return window.filter { calendar.isDateInToday($0.timestamp) }
    }

    private var currentContract: ContractVersion? {
        PunchRecorder.contract(for: employee.id, on: .now, in: context)
    }

    private var suggested: PunchType {
        let expectsBreak = (currentContract?.breakDurationMinutes ?? 60) > 0
        return PunchSequence.suggestedNext(after: window.map(\.type), expectsBreak: expectsBreak)
    }

    private var status: JourneyStatus {
        PunchSequence.status(after: window.map(\.type))
    }

    /// Marcações da jornada em aberto, com horário.
    private var openJourney: [(type: PunchType, date: Date)] {
        let open = PunchSequence.openJourney(window.map(\.type))
        return window.suffix(open.count).map { (type: $0.type, date: $0.timestamp) }
    }

    private var currentReminder: Reminder? {
        guard remindersOn else { return nil }
        return Reminders.active(
            terms: currentContract?.terms,
            journey: openJourney,
            now: now,
            settings: ReminderSettings(breakLeadMinutes: breakLead, endLeadMinutes: endLead),
            calendar: JornadaService.calendar
        )
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    header
                    ClockFace()
                    statusRow
                    if let reminder = currentReminder {
                        ReminderBanner(reminder: reminder)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if let message = clock.lastAlertMessage {
                        alertBanner(message)
                    }
                    buttons
                    todayList
                }
                .padding(sizeClass == .regular ? 32 : 16)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            if let confirmation {
                ConfirmationOverlay(punch: confirmation) {
                    self.confirmation = nil
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: confirmation?.id)
        .sheet(item: $pendingType) { type in
            PinPadView(employee: employee, type: type) {
                pendingType = nil
                register(type)
            } onCancel: {
                pendingType = nil
            }
        }
        .fullScreenCover(isPresented: $showAdmin) {
            AdminView(employee: employee)
        }
        .sheet(isPresented: $askRecordsPin) {
            PinPadView(employee: employee, type: .entrada, title: "Meus registros") {
                askRecordsPin = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showRecords = true }
            } onCancel: {
                askRecordsPin = false
            }
        }
        .fullScreenCover(isPresented: $showRecords) {
            EmployeeRecordsView(employee: employee)
        }
        .alert("Não foi possível registrar", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
        .alert(
            "Ainda faltam \(earlyReturnMinutes ?? 0) min de intervalo",
            isPresented: Binding(get: { earlyReturnMinutes != nil }, set: { if !$0 { earlyReturnMinutes = nil } })
        ) {
            Button("Continuar no intervalo", role: .cancel) { earlyReturnMinutes = nil }
            Button("Registrar o retorno agora") {
                earlyReturnMinutes = nil
                pendingType = .fimIntervalo
            }
        } message: {
            Text("O intervalo previsto é de \(currentContract?.breakDurationMinutes ?? 0) minutos. Se precisar voltar antes, você pode registrar o retorno mesmo assim.")
        }
        .animation(.easeInOut, value: currentReminder?.id)
        .onReceive(Timer.publish(every: 10, on: .main, in: .common).autoconnect()) { date in
            now = date
            playReminderSoundIfNeeded()
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: - Partes da tela

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(employee.fullName)
                    .font(.title.bold())
                TimelineView(.everyMinute) { context in
                    Text(Formatters.longDate.string(from: context.date).capitalizedFirst)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                Task {
                    switch await AdminAuth.authenticate() {
                    case .granted:
                        context.audit(.acessoAdministrativo, "Acesso à área administrativa.")
                        showAdmin = true
                    case .denied(let message):
                        authError = message
                    }
                }
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.secondary)
                    .padding(8)
            }
            .accessibilityLabel("Área administrativa")
            .popover(isPresented: Binding(get: { authError != nil }, set: { if !$0 { authError = nil } })) {
                Text(authError ?? "").padding().frame(maxWidth: 320)
            }
        }
    }

    private var statusRow: some View {
        FlowLayout(spacing: 8) {
            StatusPill(icon: Theme.icon(for: network.status), text: network.status.label, color: network.status == .wifi ? .green : .orange)
            StatusPill(icon: "person.fill.checkmark", text: status.label, color: Theme.brand)
            if let today = JornadaService.today(employee: employee, context: context), today.workedMinutes > 0 {
                StatusPill(
                    icon: "hourglass",
                    text: "Hoje: \(TimeText.duration(minutes: today.workedMinutes))",
                    color: Theme.secondary
                )
            }
            if let last = window.last {
                StatusPill(
                    icon: "clock.arrow.circlepath",
                    text: "Último: \(last.type.label) às \(Formatters.shortTime.string(from: last.timestamp))",
                    color: Theme.secondary
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func alertBanner(_ message: String) -> some View {
        Label(message + " Avise o empregador.", systemImage: "exclamationmark.triangle.fill")
            .font(.callout)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var buttons: some View {
        let compact = sizeClass != .regular
        let spacing: CGFloat = compact ? 10 : 16
        let columns = [GridItem(.flexible(), spacing: spacing), GridItem(.flexible(), spacing: spacing)]
        return VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: spacing) {
                ForEach(PunchType.allCases, id: \.self) { type in
                    PunchButton(type: type, isSuggested: type == suggested, compact: compact) {
                        if remindersOn, type == .fimIntervalo,
                           let left = Reminders.breakMinutesLeft(terms: currentContract?.terms, journey: openJourney, now: .now) {
                            earlyReturnMinutes = left
                            return
                        }
                        pendingType = type
                    }
                }
            }
            Text("Próxima marcação sugerida: \(suggested.label). Você pode registrar qualquer outra se precisar.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                askRecordsPin = true
            } label: {
                Label("Meus registros e folhas de ponto", systemImage: "person.text.rectangle")
                    .font(.callout)
            }
            .buttonStyle(.bordered)
            .padding(.top, 4)
        }
    }

    private var todayList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Registros da jornada")
                .font(.headline)
            if todayPunches.isEmpty {
                Text("Nenhum registro ainda hoje.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(todayPunches) { punch in
                    HStack {
                        Image(systemName: Theme.icon(for: punch.type))
                            .foregroundStyle(Theme.color(for: punch.type))
                        Text(punch.type.label)
                        if !punch.flags.isEmpty {
                            Image(systemName: "exclamationmark.circle")
                                .foregroundStyle(.orange)
                                .accessibilityLabel("Com observações")
                        }
                        Spacer()
                        Text(Formatters.time(punch.timestamp, in: punch.localTimeZone))
                            .monospacedDigit()
                    }
                    .font(.title3)
                    .padding(.vertical, 4)
                    Divider()
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Avisos

    /// Toca o som uma vez quando o aviso aparece e outra vez no horário previsto.
    private func playReminderSoundIfNeeded() {
        guard let reminder = currentReminder else { return }
        let key = reminder.id + (reminder.minutesLeft == 0 ? "-agora" : "")
        guard !playedReminders.contains(key) else { return }
        playedReminders.insert(key)
        if reminder.minutesLeft == 0 { playedReminders.insert(reminder.id) }
        if soundOn { ReminderPreferences.playSound() }
        UIAccessibility.post(notification: .announcement, argument: reminder.title)
    }

    // MARK: - Registro

    private func register(_ type: PunchType) {
        do {
            let punch = try PunchRecorder.record(
                type,
                employee: employee,
                context: context,
                network: network.status,
                clockFlags: clock.flagsForNewPunch()
            )
            AudioServicesPlaySystemSound(1407)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            confirmation = punch
            // Primeira marcação após a virada do mês: gera a folha preliminar do mês anterior.
            ReportService.ensurePreviousMonthPreliminary(employee: employee, context: context)
        } catch {
            saveError = error.localizedDescription
        }
    }
}

extension String {
    var capitalizedFirst: String {
        prefix(1).uppercased() + dropFirst()
    }
}

// MARK: - Componentes

struct ClockFace: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(Formatters.time.string(from: context.date))
                .font(.system(size: 96, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityLabel("Hora atual")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

struct StatusPill: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(.callout.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

struct PunchButton: View {
    let type: PunchType
    let isSuggested: Bool
    /// Versão menor para o iPhone (tela estreita).
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 6 : 10) {
                Image(systemName: Theme.icon(for: type))
                    .font(.system(size: compact ? 28 : 44))
                Text(type.buttonTitle)
                    .font(compact ? .headline : .title2.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: compact ? 96 : 140)
            .foregroundStyle(.white)
            .background(Theme.color(for: type).opacity(isSuggested ? 1 : 0.55))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay {
                if isSuggested {
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(Color.primary.opacity(0.35), lineWidth: 4)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(isSuggested ? "Próxima marcação sugerida" : "")
    }
}

/// Distribui as etiquetas em linhas, quebrando quando não cabem na largura.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX + (bounds.width - row.width) / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.init(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      proposal: .init(width: min(size.width, bounds.width), height: size.height))
                x += min(size.width, bounds.width) + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.init(width: width, height: nil))
            let itemWidth = min(size.width, width)
            let needed = current.indices.isEmpty ? itemWidth : current.width + spacing + itemWidth
            if needed > width && !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? itemWidth : current.width + spacing + itemWidth
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

struct ConfirmationOverlay: View {
    let punch: Punch
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 90))
                    .foregroundStyle(.green)
                Text(punch.type.confirmationTitle)
                    .font(.title.bold())
                Text(Formatters.time(punch.timestamp, in: punch.localTimeZone))
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(Formatters.dayMonth.string(from: punch.timestamp))
                    .foregroundStyle(.secondary)
                if punch.type == .saida {
                    Text("Tenha um bom descanso!")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Theme.brand)
                }
                if !punch.flags.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(punch.flags, id: \.self) { flag in
                            Label(flag.label, systemImage: "info.circle")
                                .font(.callout)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                Button("OK", action: onDismiss)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            .padding(32)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .padding()
        }
        .task {
            try? await Task.sleep(for: .seconds(6))
            onDismiss()
        }
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Avisos de horário

enum ReminderPreferences {
    static let enabledKey = "avisos.ativos"
    static let soundKey = "avisos.som"
    static let breakLeadKey = "avisos.antecedenciaIntervalo"
    static let endLeadKey = "avisos.antecedenciaSaida"

    /// Som curto do sistema, tocado duas vezes. Segue o volume do iPad.
    static func playSound() {
        AudioServicesPlayAlertSound(1005)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { AudioServicesPlayAlertSound(1005) }
    }
}

struct ReminderBanner: View {
    let reminder: Reminder

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: reminder.kind == .breakStart ? "cup.and.saucer.fill" : "door.left.hand.open")
                .font(.system(size: 34))
            VStack(alignment: .leading, spacing: 4) {
                Text(reminder.title)
                    .font(.title3.bold())
                Text(reminder.detail(time: Formatters.shortTime.string(from: reminder.scheduled)))
                    .font(.callout)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .background(reminder.kind == .breakStart ? Color.blue : Color.orange)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

/// Configuração dos avisos (área administrativa).
struct ReminderSettingsView: View {
    @AppStorage(ReminderPreferences.enabledKey) private var remindersOn = true
    @AppStorage(ReminderPreferences.soundKey) private var soundOn = true
    @AppStorage(ReminderPreferences.breakLeadKey) private var breakLead = 5
    @AppStorage(ReminderPreferences.endLeadKey) private var endLead = 10

    var body: some View {
        Form {
            Section {
                Toggle("Mostrar avisos na tela de ponto", isOn: $remindersOn)
                Toggle("Tocar som", isOn: $soundOn)
                    .disabled(!remindersOn)
                Button("Testar o som") { ReminderPreferences.playSound() }
            } footer: {
                Text("Os avisos seguem a jornada contratual e só aparecem com o PontoCasa aberto na tela. Eles nunca impedem uma marcação. O som segue o volume do iPad.")
            }
            Section("Quando avisar") {
                Stepper("Intervalo: \(breakLead) min antes", value: $breakLead, in: 1...30)
                Stepper("Saída: \(endLead) min antes", value: $endLead, in: 1...60)
            }
            Section("Mensagens") {
                Label("\"Hora de iniciar seu intervalo\", antes do intervalo previsto.", systemImage: "cup.and.saucer")
                Label("\"Ainda faltam X min de intervalo\", se tentar registrar o retorno antes de completar o intervalo. Ela pode registrar mesmo assim.", systemImage: "timer")
                Label("\"Faltam X minutos para o término da sua jornada\", antes da saída prevista.", systemImage: "door.left.hand.open")
                Label("\"Tenha um bom descanso!\", ao registrar a saída.", systemImage: "moon.stars")
            }
        }
        .navigationTitle("Avisos de horário")
    }
}
