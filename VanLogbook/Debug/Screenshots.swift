#if DEBUG
import SwiftUI
import SwiftData
import UIKit

/// App Store screenshots with a made-up trip. Launch a debug build with
/// `-screenshot logbook` (or map, van, spend, night, fuel, cost, warrant, detail, summary, budget, wof): the app then uses an
/// in-memory logbook, so nothing real is read or changed. Not in release builds.
enum Screenshots {
    enum Screen: String { case logbook, map, van, spend, night, fuel, cost, warrant, detail, summary, budget, wof }

    static let screen = UserDefaults.standard.string(forKey: "screenshot").flatMap(Screen.init(rawValue:))
    static var isActive: Bool { screen != nil }

    static var startTab: ContentView.Tab {
        switch screen {
        case .map: .map
        case .van, .fuel, .warrant, .wof: .van
        case .spend, .cost, .budget: .spend
        default: .logbook
        }
    }

    static func makeContainer() throws -> ModelContainer {
        let container = try ModelContainer(for: Stay.self, VanEntry.self, Expense.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        for stay in stays { context.insert(stay) }
        for entry in vanEntries { context.insert(entry) }
        for expense in expenses { context.insert(expense) }
        try context.save()
        return container
    }

    private static var isFrench: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("fr") == true }

    private static func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
    }

    private static var stays: [Stay] {
        let nights: [(String, Double, Double, String, CampType, Double, Set<Facility>, Int)] = [
            ("Bay of Islands", -35.283, 174.091, "Northland", .holidayPark, 46, [.toilet, .shower, .kitchen, .power, .wifi], 4),
            ("Coromandel", -36.761, 175.498, "Waikato", .doc, 15, [.toilet, .drinkingWater], 5),
            ("Raglan", -37.801, 174.871, "Waikato", .holidayPark, 44, [.toilet, .shower, .kitchen, .laundry], 4),
            ("Taupō", -38.686, 176.070, "Waikato", .freedom, 0, [.toilet], 4),
            ("Whanganui", -39.930, 175.048, "Manawatū-Whanganui", .privateLand, 15, [.toilet, .drinkingWater, .petFriendly], 4),
            ("Wellington", -41.290, 174.779, "Wellington", .holidayPark, 52, [.toilet, .shower, .power, .wifi], 3),
            ("Golden Bay", -40.822, 172.807, "Tasman", .doc, 15, [.toilet, .drinkingWater], 5),
            ("Punakaiki", -42.114, 171.336, "West Coast", .holidayPark, 48, [.toilet, .shower, .kitchen], 5),
            ("Hokitika", -42.717, 170.965, "West Coast", .freedom, 0, [.toilet], 4),
            ("Wānaka", -44.697, 169.132, "Otago", .holidayPark, 50, [.toilet, .shower, .kitchen, .laundry, .wifi], 5),
            ("Te Anau", -45.414, 167.718, "Southland", .privateLand, 20, [.toilet, .drinkingWater], 4),
            ("Aoraki / Mount Cook", -43.734, 170.096, "Canterbury", .doc, 18, [.toilet, .drinkingWater], 5),
        ]
        return nights.enumerated().map { index, n in
            let last = index == nights.count - 1
            return Stay(date: daysAgo((nights.count - 1 - index) * 2), latitude: n.1, longitude: n.2,
                        placeName: n.0, region: n.3, campType: n.4, cost: n.5, facilities: n.6, rating: n.7,
                        notes: last ? (isFrench ? "Vue sur les sommets au réveil. Nuit fraîche, prendre une couverture."
                                                : "Woke up to the peaks. Cold night, bring a blanket.") : "")
        }
    }

    private static var vanEntries: [VanEntry] {
        [
            VanEntry(date: daysAgo(21), kind: .service, cost: 245, odometer: 218_400,
                     title: isFrench ? "Vidange et filtres" : "Oil and filter change", placeName: "Auckland",
                     latitude: -36.90, longitude: 174.80),
            VanEntry(date: daysAgo(21), kind: .wof, cost: 75, odometer: 218_400, placeName: "Auckland",
                     wofExpiry: Calendar.current.date(byAdding: .month, value: 5, to: .now)),
            VanEntry(date: daysAgo(20), kind: .ruc, cost: 170, odometer: 218_420, rucValidToKm: 221_400),
            VanEntry(date: daysAgo(20), kind: .selfContainment, cost: 120, odometer: 218_420,
                     selfContainedExpiry: Calendar.current.date(byAdding: .month, value: 40, to: .now)),
            fuel(19, 218_520, 48.20, 1.899, "Whangārei", -35.725, 174.323),
            fuel(13, 219_110, 55.46, 1.879, "Taupō", -38.690, 176.080),
            fuel(7, 219_690, 53.94, 1.919, "Westport", -41.754, 171.603),
            fuel(1, 220_260, 52.40, 1.899, "Twizel", -44.257, 170.099, photo: receipt),
        ]
    }

    private static var expenses: [Expense] {
        [
            Expense(date: daysAgo(17), category: .groceries, cost: 74.60),
            Expense(date: daysAgo(12), category: .transport, cost: 248, title: isFrench ? "Ferry du détroit de Cook" : "Cook Strait ferry"),
            Expense(date: daysAgo(9), category: .groceries, cost: 88.15),
            Expense(date: daysAgo(6), category: .laundry, cost: 12),
            Expense(date: daysAgo(4), category: .activities, cost: 95, title: isFrench ? "Kayak" : "Kayak trip"),
            Expense(date: daysAgo(3), category: .eatingOut, cost: 27.50, title: "Fish and chips"),
            Expense(date: daysAgo(1), category: .groceries, cost: 63.40),
        ]
    }

    private static func fuel(_ days: Int, _ odometer: Int, _ litres: Double, _ price: Double, _ place: String,
                             _ latitude: Double, _ longitude: Double, photo: Data? = nil) -> VanEntry {
        VanEntry(date: daysAgo(days), kind: .fuel, cost: (litres * price * 100).rounded() / 100, odometer: odometer,
                 litres: litres, pricePerLitre: price, placeName: place,
                 latitude: latitude, longitude: longitude, photoData: photo)
    }

    /// A drawn receipt, from no real station.
    private static var receipt: Data? {
        let size = CGSize(width: 900, height: 640)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor(red: 0.27, green: 0.20, blue: 0.36, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.98, alpha: 1).setFill()
            context.fill(CGRect(x: 140, y: 30, width: 620, height: 610))
            let lines = [("FUEL RECEIPT", ""), ("Diesel", ""), ("Litres", "52.40"), ("$/L", "1.899"), ("TOTAL", "$99.51")]
            for (index, line) in lines.enumerated() {
                let font = UIFont.monospacedSystemFont(ofSize: 46, weight: index == 0 || index == 4 ? .bold : .regular)
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
                let y = 80 + CGFloat(index) * 100
                (line.0 as NSString).draw(at: CGPoint(x: 190, y: y), withAttributes: attributes)
                let width = (line.1 as NSString).size(withAttributes: attributes).width
                (line.1 as NSString).draw(at: CGPoint(x: 710 - width, y: y), withAttributes: attributes)
            }
        }.jpegData(compressionQuality: 0.9)
    }
}

/// Opens the sheet a screenshot needs, on top of its tab.
struct ScreenshotSheet: ViewModifier {
    @Query(sort: \Stay.date, order: .reverse) private var stays: [Stay]
    @Query(sort: \VanEntry.date, order: .reverse) private var vanEntries: [VanEntry]
    @State private var stay: Stay?
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @State private var entry: VanEntry?
    @State private var expense: Expense?
    @State private var detail: Stay?
    @State private var showingSummary = false

    func body(content: Content) -> some View {
        content
            .sheet(item: $stay) { StayEditorView(stay: $0) }
            .sheet(item: $entry) { VanEntryEditorView(entry: $0, kind: $0.kind) }
            .sheet(item: $expense) { ExpenseEditorView(expense: $0) }
            .sheet(item: $detail) { stay in NavigationStack { StayDetailView(stay: stay) } }
            .sheet(isPresented: $showingSummary) { TripSummaryView() }
            .onAppear {
                if Screenshots.screen == .detail { detail = stays.first }
                if Screenshots.screen == .summary { showingSummary = true }
                if Screenshots.screen == .wof { entry = vanEntries.first { $0.kind == .wof } }
                // Kept in the simulator's settings, so take the other Spend picture first.
                if Screenshots.screen == .budget { UserDefaults.standard.set(400.0, forKey: "weeklyBudget") }
                if Screenshots.screen == .night { stay = stays.first }
                if Screenshots.screen == .fuel { entry = vanEntries.first }
                if Screenshots.screen == .warrant { entry = vanEntries.first { $0.kind == .selfContainment } }
                if Screenshots.screen == .cost { expense = expenses.first }
            }
    }
}
#endif
