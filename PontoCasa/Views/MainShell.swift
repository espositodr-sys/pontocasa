import SwiftUI
import SwiftData
import PontoCasaCore

/// As quatro seções do app. Só "Ponto" é livre; as outras pedem Face ID,
/// Touch ID ou o código do aparelho.
enum AppSection: String, CaseIterable, Identifiable {
    case ponto, relatorios, historico, ajustes

    var id: String { rawValue }

    func title(compact: Bool) -> String {
        switch self {
        case .ponto: return "Ponto"
        case .relatorios: return "Relatórios"
        case .historico: return "Histórico"
        case .ajustes: return compact ? "Ajustes" : "Configurações"
        }
    }

    var icon: String {
        switch self {
        case .ponto: return "house.fill"
        case .relatorios: return "chart.bar.fill"
        case .historico: return "clock.arrow.circlepath"
        case .ajustes: return "gearshape.fill"
        }
    }

    var isProtected: Bool { self != .ponto }
}

/// Estrutura principal: barra de abas embaixo no iPhone e menu lateral no iPad.
struct MainShell: View {
    let employee: Employee

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase

    @Query(filter: #Predicate<AuditEvent> { $0.isAlert == true })
    private var alerts: [AuditEvent]

    @State private var selection: AppSection
    @State private var unlocked: Bool
    @State private var unlockedAt = Date()

    /// Depois deste tempo numa seção protegida, o app volta sozinho para o ponto.
    static let autoLockMinutes = 15

    init(employee: Employee, initial: AppSection = .ponto, unlocked: Bool = false) {
        self.employee = employee
        _selection = State(initialValue: initial)
        _unlocked = State(initialValue: unlocked)
    }

    var body: some View {
        Group {
            if sizeClass == .regular {
                HStack(spacing: 0) {
                    SideMenu(selection: $selection, badges: badges, unlocked: unlocked, lock: lock)
                    Divider().ignoresSafeArea()
                    content
                }
            } else {
                content
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        BottomTabBar(selection: $selection, badges: badges)
                    }
            }
        }
        .background(Casa.cream.ignoresSafeArea())
        .onChange(of: selection) { _, new in
            if new == .ponto {
                unlocked = false
            } else {
                unlockedAt = .now
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { lock() }
        }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { now in
            if selection.isProtected, unlocked,
               now.timeIntervalSince(unlockedAt) > Double(Self.autoLockMinutes * 60) {
                lock()
            }
        }
    }

    private var badges: [AppSection: Bool] {
        [.historico: !alerts.isEmpty, .ajustes: BackupService.isExportOverdue]
    }

    private func lock() {
        unlocked = false
        selection = .ponto
    }

    @ViewBuilder
    private var content: some View {
        if selection == .ponto {
            PunchClockView(employee: employee)
        } else if !unlocked {
            LockedSectionView(section: selection) {
                context.audit(.acessoAdministrativo, "Acesso à área administrativa (\(selection.title(compact: false))).")
                unlockedAt = .now
                unlocked = true
            } onCancel: {
                selection = .ponto
            }
        } else {
            NavigationStack {
                switch selection {
                case .relatorios: ReportsHomeView(employee: employee)
                case .historico: HistoryHomeView(employee: employee)
                default: SettingsHomeView(employee: employee)
                }
            }
            .id(selection)
        }
    }
}

/// Tela de bloqueio das seções do empregador.
struct LockedSectionView: View {
    let section: AppSection
    let onUnlock: () -> Void
    let onCancel: () -> Void

    @State private var message: String?

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Casa.terracotta.gradient)
                .clipShape(Circle())
            Text(section.title(compact: false))
                .font(Casa.title(30, weight: .bold))
                .foregroundStyle(Casa.ink)
            Text("Área do empregador. Confirme com Face ID, Touch ID ou o código do aparelho.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Casa.inkSoft)
                .frame(maxWidth: 420)
            Button {
                Task { await authenticate() }
            } label: {
                Label("Entrar", systemImage: "faceid")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: 280, minHeight: 52)
                    .background(Casa.terracotta)
                    .clipShape(Capsule())
            }
            .buttonStyle(PressableStyle())
            Button("Voltar para o ponto", action: onCancel)
                .foregroundStyle(Casa.inkSoft)
            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(Casa.terracotta)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack(alignment: .bottom) {
                Casa.cream
                TileFooter(height: 100)
            }
            .ignoresSafeArea()
        }
        .task(id: section) {
            message = nil
            await authenticate()
        }
    }

    private func authenticate() async {
        switch await AdminAuth.authenticate(reason: "Abrir \(section.title(compact: false)) no PontoCasa") {
        case .granted: onUnlock()
        case .denied(let text): message = text
        }
    }
}

/// Barra de abas do iPhone.
struct BottomTabBar: View {
    @Binding var selection: AppSection
    let badges: [AppSection: Bool]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppSection.allCases) { section in
                let selected = section == selection
                Button {
                    selection = section
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: section.icon)
                            .font(.system(size: 22, weight: .semibold))
                            .frame(height: 28)
                            .overlay(alignment: .topTrailing) {
                                if badges[section] == true {
                                    Circle().fill(Casa.terracotta).frame(width: 9, height: 9).offset(x: 5, y: -3)
                                }
                            }
                        Text(section.title(compact: true))
                            .font(.caption.weight(selected ? .bold : .medium))
                    }
                    .foregroundStyle(selected ? Casa.terracotta : Casa.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 8)
        .background(
            Casa.paper
                .shadow(color: Casa.honey.opacity(0.18), radius: 10, y: -3)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

/// Menu lateral do iPad.
struct SideMenu: View {
    @Binding var selection: AppSection
    let badges: [AppSection: Bool]
    let unlocked: Bool
    let lock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BrandMark(showsTagline: false)
                .padding(.bottom, 24)
            ForEach(AppSection.allCases) { section in
                let selected = section == selection
                Button {
                    selection = section
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: section.icon)
                            .font(.title3.weight(.semibold))
                            .frame(width: 30)
                        Text(section.title(compact: false))
                            .font(.headline)
                            .lineLimit(1)
                            .fixedSize()
                        Spacer()
                        if badges[section] == true {
                            Circle().fill(Casa.terracotta).frame(width: 9, height: 9)
                        } else if section.isProtected && !(unlocked && selected) {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(Casa.inkSoft.opacity(0.6))
                        }
                    }
                    .foregroundStyle(selected ? Casa.ink : Casa.inkSoft)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(selected ? Casa.butter.opacity(0.75) : .clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
            if unlocked && selection.isProtected {
                Button(action: lock) {
                    Label("Bloquear", systemImage: "lock.fill")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Casa.terracotta)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 28)
        .padding(.bottom, 20)
        .frame(width: 260)
        .frame(maxHeight: .infinity)
        .background(Casa.paper.opacity(0.7).ignoresSafeArea())
    }
}
