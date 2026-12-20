import SwiftUI
import SwiftData

@main
struct VanLogbookApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        // Local, on-device store only. No iCloud entitlement, so nothing syncs.
        .modelContainer(for: Stay.self)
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
