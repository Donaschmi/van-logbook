import SwiftUI
import SwiftData

@main
struct VanLogbookApp: App {
    // Local, on-device store only. No iCloud entitlement, so nothing syncs.
    let container: ModelContainer = {
        do {
            return try ModelContainer(for: Stay.self)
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
                }
        }
        .modelContainer(container)
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            StayListView()
                .tabItem { Label("Logbook", systemImage: "book.closed") }
            StaysMapView()
                .tabItem { Label("Map", systemImage: "map") }
            SpendView()
                .tabItem { Label("Spend", systemImage: "chart.bar") }
        }
    }
}
