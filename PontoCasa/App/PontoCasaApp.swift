import SwiftUI
import SwiftData

@main
struct PontoCasaApp: App {
    @State private var network = NetworkMonitor()
    @State private var clock = ClockMonitor()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(network)
                .environment(clock)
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
