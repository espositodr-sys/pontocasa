import SwiftUI
import SwiftData

@main
struct PontoCasaApp: App {
    @State private var network = NetworkMonitor()
    @State private var clock = ClockMonitor()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let screen = DemoMode.screen {
                DemoRootView(screen: screen)
                    .environment(network)
                    .environment(clock)
                    .modelContainer(DemoMode.container)
                    .preferredColorScheme(.light)
            } else {
                RootView()
                    .environment(network)
                    .environment(clock)
                    .preferredColorScheme(.light)
            }
            #else
            RootView()
                .environment(network)
                .environment(clock)
                .preferredColorScheme(.light)
            #endif
        }
        .modelContainer(for: [
            Employer.self,
            Employee.self,
            ContractVersion.self,
            Punch.self,
            AuditEvent.self,
            OccurrenceRecord.self,
            CustomHoliday.self,
            PunchAdjustment.self,
            MonthReport.self,
        ])
    }
}
