import SwiftUI
import SwiftData

@main
struct VanLogbookApp: App {
    @Environment(\.scenePhase) private var scenePhase
    // Local, on-device store only. No iCloud entitlement, so nothing syncs.
    let container: ModelContainer = {
        do {
            #if DEBUG
            if Screenshots.isActive { return try Screenshots.makeContainer() }
            #endif
            return try ModelContainer(for: Stay.self, VanEntry.self, Expense.self)
        } catch {
            fatalError("Couldn't open the logbook store: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Any save (new night, edit, delete, restore) triggers an auto-backup.
                .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
                    AutoBackup.shared.scheduleBackup(container: container)
                    Task { await EveningReminder.reschedule(container: container) }
                }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await EveningReminder.reschedule(container: container) }
            }
        }
    }
}

struct ContentView: View {
    enum Tab { case logbook, map, van, spend }

    #if DEBUG
    @State private var tab = Screenshots.startTab
    #else
    @State private var tab = Tab.logbook
    #endif

    var body: some View {
        TabView(selection: $tab) {
            StayListView()
                .tabItem { Label("Logbook", systemImage: "book.closed") }
                .tag(Tab.logbook)
            StaysMapView()
                .tabItem { Label("Map", systemImage: "map") }
                .tag(Tab.map)
            VanView()
                .tabItem { Label("Van", systemImage: "fuelpump") }
                .tag(Tab.van)
            SpendView()
                .tabItem { Label("Spend", systemImage: "chart.bar") }
                .tag(Tab.spend)
        }
        #if DEBUG
        .modifier(ScreenshotSheet())
        #endif
    }
}
