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
    @Query(sort: \Employer.createdAt) private var employers: [Employer]

    @State private var pendingType: PunchType?
    @State private var confirmation: Punch?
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
            background
            GeometryReader { geo in
                ScrollView {
                    layout(width: geo.size.width)
                        .padding(.horizontal, sizeClass == .regular ? 36 : 16)
                        .padding(.top, sizeClass == .regular ? 28 : 8)
                        .padding(.bottom, 48)
                        .frame(maxWidth: .infinity)
                }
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

    private var regular: Bool { sizeClass == .regular }

    /// Fundo creme com um canto de piso hidráulico, como no modelo.
    private var background: some View {
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(colors: [Color(hex: 0xFCF5EA), Color(hex: 0xF6E8D5)], startPoint: .top, endPoint: .bottom)
            TileCorner(tileSize: regular ? 58 : 40)
                .frame(width: regular ? 440 : 250, height: regular ? 270 : 150)
        }
        .ignoresSafeArea()
    }

    /// iPad deitado: duas colunas. iPad em pé e iPhone: uma coluna.
    @ViewBuilder
    private func layout(width: CGFloat) -> some View {
        if regular && width >= 960 {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 22) {
                    greeting
                    ClockFace()
                    notices
                    buttons
                }
                .frame(maxWidth: 560)
                VStack(spacing: 20) {
                    networkCard
                    todayCard
                    recordsButton
                }
                .frame(width: 330)
            }
        } else {
            VStack(alignment: .leading, spacing: regular ? 20 : 14) {
                if !regular {
                    BrandMark(compact: true)
                }
                greeting
                networkCard
                ClockFace(compact: !regular)
                notices
                buttons
                todayCard
                recordsButton
            }
            .frame(maxWidth: 600)
        }
    }

    private var greeting: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 4) {
                Text("\(Theme.greeting(at: context.date))!")
                    .font(Casa.title(regular ? 44 : 32, weight: .bold))
                    .foregroundStyle(Casa.ink)
                Text(Formatters.longDate.string(from: context.date).capitalizedFirst)
                    .font(regular ? .title3 : .callout)
                    .foregroundStyle(Casa.ink.opacity(0.8))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Nome da casa a partir do sobrenome do empregador ("Casa Esposito").
    private var householdName: String {
        guard let name = employers.first?.fullName else { return "Nossa casa" }
        let words = name.split(separator: " ").filter { !$0.hasPrefix("(") }
        return words.last.map { "Casa \($0)" } ?? "Nossa casa"
    }

    private var isConnected: Bool {
        [.wifi, .cabo, .celular, .outra].contains(network.status)
    }

    private var networkText: String {
        switch network.status {
        case .wifi, .cabo, .outra: return "Conectado"
        case .celular: return "Conectado (dados móveis)"
        case .offline: return "Sem internet: o ponto funciona assim mesmo"
        case .desconhecido: return "Verificando a conexão..."
        }
    }

    private var networkCard: some View {
        HStack(spacing: 14) {
            Image(systemName: Theme.icon(for: network.status))
                .font(.title2.weight(.semibold))
                .foregroundStyle(isConnected ? Casa.online : Casa.terracotta)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(householdName)
                    .font(.headline)
                    .foregroundStyle(Casa.ink)
                Text(networkText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isConnected ? Casa.online : Casa.terracotta)
            }
            Spacer(minLength: 8)
            Image(systemName: "house")
                .font(.title3)
                .foregroundStyle(Casa.ink)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Casa.paper)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Casa.ink.opacity(0.06)))
        .shadow(color: Casa.honey.opacity(0.14), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var notices: some View {
        if let reminder = currentReminder {
            ReminderBanner(reminder: reminder)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
        if let message = clock.lastAlertMessage {
            alertBanner(message)
        }
    }

    private func alertBanner(_ message: String) -> some View {
        Label(message + " Avise o empregador.", systemImage: "exclamationmark.triangle.fill")
            .font(.callout)
            .foregroundStyle(Casa.ink)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Casa.butter.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var buttons: some View {
        let spacing: CGFloat = regular ? 16 : 12
        let columns = [GridItem(.flexible(), spacing: spacing), GridItem(.flexible(), spacing: spacing)]
        return LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(PunchType.allCases, id: \.self) { type in
                PunchButton(type: type, isSuggested: type == suggested, compact: !regular) {
                    if remindersOn, type == .fimIntervalo,
                       let left = Reminders.breakMinutesLeft(terms: currentContract?.terms, journey: openJourney, now: .now) {
                        earlyReturnMinutes = left
                        return
                    }
                    pendingType = type
                }
            }
        }
    }

    private var recordsButton: some View {
        Button {
            askRecordsPin = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "person.text.rectangle")
                    .font(.title3)
                    .foregroundStyle(Casa.serene)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Meus registros")
                        .font(.headline)
                        .foregroundStyle(Casa.ink)
                    Text("Horas do mês, ajustes e folhas")
                        .font(.caption)
                        .foregroundStyle(Casa.inkSoft)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Casa.inkSoft)
            }
            .casaCard(padding: 16)
        }
        .buttonStyle(.plain)
    }

    /// Última marcação de cada tipo na jornada (ou no dia).
    private func latest(_ type: PunchType) -> Punch? {
        todayPunches.last { $0.type == type }
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label {
                    Text("Registros de hoje")
                } icon: {
                    Image(systemName: "calendar.badge.clock")
                        .foregroundStyle(Color(hex: 0xE08A3C))
                }
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Casa.ink)
                Spacer()
                Text(status.label)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(statusColor.opacity(0.18))
                    .foregroundStyle(statusColor == Casa.butter ? Casa.honey : statusColor)
                    .clipShape(Capsule())
            }
            VStack(spacing: 0) {
                ForEach(PunchType.allCases, id: \.self) { type in
                    let punch = latest(type)
                    HStack(spacing: 12) {
                        Image(systemName: Theme.icon(for: type))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.accent(for: type))
                            .frame(width: 28)
                        Text(Theme.todayLabel(for: type))
                            .foregroundStyle(Casa.ink)
                        if let punch, !punch.flags.isEmpty {
                            Image(systemName: "exclamationmark.circle")
                                .foregroundStyle(Casa.terracotta)
                                .accessibilityLabel("Com observações")
                        }
                        Spacer()
                        Text(punch.map { Formatters.shortTime.string(from: $0.timestamp) } ?? "—")
                            .font(.body.monospacedDigit().weight(punch == nil ? .regular : .semibold))
                            .foregroundStyle(punch == nil ? Casa.inkSoft : Casa.ink)
                    }
                    .padding(.vertical, 10)
                    if type != .saida {
                        Divider().overlay(Casa.cream)
                    }
                }
            }
            if todayPunches.count > PunchType.allCases.count {
                Text("\(todayPunches.count) marcações nesta jornada. Veja todas em Meus registros.")
                    .font(.caption)
                    .foregroundStyle(Casa.inkSoft)
            }
            if let today = JornadaService.today(employee: employee, context: context), today.workedMinutes > 0 {
                Label("Trabalhado hoje: \(TimeText.duration(minutes: today.workedMinutes))", systemImage: "hourglass")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Casa.serene)
            }
        }
        .casaCard()
    }

    private var statusColor: Color {
        switch status {
        case .trabalhando: return Casa.sage
        case .emIntervalo: return Casa.butter
        case .jornadaEncerrada: return Casa.terracotta
        case .foraDaJornada: return Casa.serene
        }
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
    var compact = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(Formatters.time.string(from: context.date))
                .font(.system(size: compact ? 60 : 96, weight: .bold, design: .serif))
                .monospacedDigit()
                .foregroundStyle(Casa.ink)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityLabel("Hora atual")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? 18 : 30)
        .background(
            LinearGradient(colors: [Color(hex: 0xFFFBF4), Color(hex: 0xFAEEDB)], startPoint: .top, endPoint: .bottom)
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
        )
        .shadow(color: Casa.honey.opacity(0.18), radius: 16, x: 0, y: 8)
    }
}

struct StatusPill: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        Group {
            if text.isEmpty {
                Image(systemName: icon)
            } else {
                Label(text, systemImage: icon)
            }
        }
            .font(.callout.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Casa.paper)
            .foregroundStyle(color)
            .clipShape(Capsule())
            .shadow(color: Casa.honey.opacity(0.12), radius: 6, y: 3)
    }
}

struct PunchButton: View {
    let type: PunchType
    let isSuggested: Bool
    /// Versão menor para o iPhone (tela estreita).
    var compact = false
    let action: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 6 : 10) {
                Image(systemName: Theme.icon(for: type))
                    .font(.system(size: compact ? 26 : 34, weight: .regular))
                // Duas linhas, como no modelo: "Registrar / entrada".
                Text(type.buttonTitle.replacingOccurrences(of: " ", with: "\n"))
                    .font(compact ? .headline.weight(.medium) : .title3.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: compact ? 108 : 136)
            .foregroundStyle(Theme.textColor(for: type))
            .background(shape.fill(Theme.gradient(for: type)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            .overlay {
                // A próxima marcação esperada ganha um contorno claro.
                shape
                    .strokeBorder(Color.white.opacity(isSuggested ? 0.9 : 0), lineWidth: 3)
                    .padding(5)
            }
            .shadow(color: Theme.color(for: type).opacity(isSuggested ? 0.5 : 0.28), radius: isSuggested ? 14 : 8, y: 6)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(type.buttonTitle)
        .accessibilityHint(isSuggested ? "Próxima marcação sugerida" : "")
    }
}

/// Afunda levemente o botão ao tocar.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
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
            Casa.ink.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: Theme.icon(for: punch.type))
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(Theme.textColor(for: punch.type))
                    .frame(width: 110, height: 110)
                    .background(Theme.color(for: punch.type).gradient)
                    .clipShape(Circle())
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 34))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Casa.sage)
                    }
                Text(punch.type.confirmationTitle)
                    .font(Casa.title(30))
                    .foregroundStyle(Casa.ink)
                    .multilineTextAlignment(.center)
                Text(Formatters.time(punch.timestamp, in: punch.localTimeZone))
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Casa.ink)
                Text(Formatters.dayMonth.string(from: punch.timestamp).capitalizedFirst)
                    .foregroundStyle(Casa.inkSoft)
                Text(Theme.friendlyMessage(for: punch.type))
                    .font(Casa.title(24))
                    .foregroundStyle(Theme.accent(for: punch.type))
                if !punch.flags.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(punch.flags, id: \.self) { flag in
                            Label(flag.label, systemImage: "info.circle")
                                .font(.callout)
                                .foregroundStyle(Casa.terracotta)
                        }
                    }
                }
                Button(action: onDismiss) {
                    Text("OK")
                        .font(.headline)
                        .frame(minWidth: 160, minHeight: 50)
                        .background(Casa.terracotta)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 4)
            }
            .padding(36)
            .frame(maxWidth: 480)
            .background(Casa.paper)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .shadow(color: .black.opacity(0.2), radius: 30, y: 12)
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
        .foregroundStyle(reminder.kind == .breakStart ? Casa.ink : .white)
        .background((reminder.kind == .breakStart ? Casa.butter : Casa.terracotta).gradient)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: (reminder.kind == .breakStart ? Casa.butter : Casa.terracotta).opacity(0.4), radius: 10, y: 5)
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
