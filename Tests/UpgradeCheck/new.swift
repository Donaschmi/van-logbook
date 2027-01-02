// Compiled with the current models: opens what old.swift wrote.
import Foundation
import SwiftData

var failures = 0
func check(_ name: String, _ condition: Bool) {
    print(condition ? "ok   \(name)" : "FAIL \(name)")
    if !condition { failures += 1 }
}

@main
struct New {
    @MainActor
    static func checkOldData(_ context: ModelContext, _ source: String) throws {
        let stays = try context.fetch(FetchDescriptor<Stay>(sortBy: [SortDescriptor(\.date)]))
        let entries = try context.fetch(FetchDescriptor<VanEntry>())
        check("\(source): 2 nights, 3 van entries", stays.count == 2 && entries.count == 3)
        let first = stays.first
        check("\(source): night", first?.placeName == "Wānaka" && first?.cost == 50 && first?.rating == 5
              && first?.campType == .holidayPark && first?.facilities == [.shower, .wifi] && first?.notes == "Lake")
        check("\(source): night photo", first?.photoData?.count == 400_000)
        let fuel = entries.first { $0.kind == .fuel }
        check("\(source): fuel", fuel?.cost == 99.51 && fuel?.litres == 52.4 && fuel?.odometer == 220_260 && fuel?.photoData?.count == 400_000)
        check("\(source): rego and RUC", entries.contains { $0.kind == .insurance && $0.regoExpiry != nil }
              && entries.contains { $0.kind == .ruc && $0.rucValidToKm == 223_000 })
        check("\(source): no green warrant yet", entries.allSatisfy { $0.selfContainedExpiry == nil })
    }

    @MainActor
    static func memoryContext() throws -> ModelContext {
        ModelContext(try ModelContainer(for: Stay.self, VanEntry.self, Expense.self,
                                        configurations: ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)))
    }

    @MainActor
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let store = ModelConfiguration(url: folder.appendingPathComponent("logbook.store"))
        let warrant = Date(timeIntervalSince1970: 1_900_000_000)

        // An update over an existing logbook.
        do {
            let context = ModelContext(try ModelContainer(for: Stay.self, VanEntry.self, Expense.self, configurations: store))
            try checkOldData(context, "update")
            context.insert(Expense(date: warrant, category: .groceries, cost: 4.5))
            context.insert(Expense(date: warrant, category: .groceries, cost: 4.5))
            context.insert(Expense(date: warrant, category: .transport, cost: 248, title: "Ferry", notes: "Windy"))
            context.insert(VanEntry(kind: .selfContainment, cost: 120, selfContainedExpiry: warrant))
            try context.save()
        }

        // Opened again, then backed up and restored on an empty phone, twice.
        let context = ModelContext(try ModelContainer(for: Stay.self, VanEntry.self, Expense.self, configurations: store))
        let expenses = try context.fetch(FetchDescriptor<Expense>())
        check("new entries are kept", expenses.count == 3)
        let backup = folder.appendingPathComponent("new-backup.json")
        try LogbookFile.make(from: context.fetch(FetchDescriptor<Stay>()), vanEntries: context.fetch(FetchDescriptor<VanEntry>()),
                             expenses: expenses, includePhotos: true).data.write(to: backup)
        let empty = try memoryContext()
        check("restore adds everything", try LogbookImport.restore(from: backup, into: empty).added == 9)
        let again = try LogbookImport.restore(from: backup, into: empty)
        check("restoring twice adds nothing", again.added == 0 && again.skipped == 9)
        let ferry = try empty.fetch(FetchDescriptor<Expense>()).first { $0.category == .transport }
        check("restored cost", ferry?.cost == 248 && ferry?.title == "Ferry" && ferry?.notes == "Windy")
        check("restored green warrant", try empty.fetch(FetchDescriptor<VanEntry>()).contains { $0.kind == .selfContainment && $0.selfContainedExpiry == warrant })

        // The spreadsheet copy.
        let costs = [Expense(date: warrant, category: .other, cost: 4.5, title: "Say \"hi\", mate", notes: "- cold")]
        func table(_ locale: String) -> String {
            String(decoding: CostsTable(stays: [], vanEntries: [], expenses: costs, locale: Locale(identifier: locale)).data, as: UTF8.self)
        }
        check("spreadsheet", table("en_NZ").contains("Other,\"Say \"\"hi\"\", mate\",,4.50,,,, - cold\r\n"))
        check("French spreadsheet", table("fr_FR").contains("Other;\"Say \"\"hi\"\", mate\";;4,50;;;; - cold\r\n"))

        // A backup made by version 1.0.
        let fromOld = try memoryContext()
        _ = try LogbookImport.restore(from: folder.appendingPathComponent("backup.json"), into: fromOld)
        try checkOldData(fromOld, "1.0 backup")

        print(failures == 0 ? "All good" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
