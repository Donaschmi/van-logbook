// Compiled with the models of version 1.0 (see run.sh): writes a logbook and a
// backup the way that version did.
import Foundation
import SwiftData

@main
struct Old {
    @MainActor
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let container = try ModelContainer(for: Stay.self, VanEntry.self,
                                           configurations: ModelConfiguration(url: folder.appendingPathComponent("logbook.store")))
        let context = ModelContext(container)
        let date = Date(timeIntervalSince1970: 1_798_000_000)
        // Large enough to be stored outside the database file.
        let photo = Data((0..<400_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })
        let stays = [
            Stay(date: date, latitude: -44.697, longitude: 169.132, placeName: "Wānaka", region: "Otago",
                 campType: .holidayPark, cost: 50, facilities: [.shower, .wifi], rating: 5, notes: "Lake", photoData: photo),
            Stay(date: date.addingTimeInterval(86_400), placeName: "Haast", region: "West Coast"),
        ]
        let entries = [
            VanEntry(date: date, kind: .fuel, cost: 99.51, odometer: 220_260, litres: 52.4, pricePerLitre: 1.899, photoData: photo),
            VanEntry(date: date, kind: .insurance, cost: 110, regoExpiry: date.addingTimeInterval(90 * 86_400)),
            VanEntry(date: date, kind: .ruc, cost: 170, odometer: 220_000, rucValidToKm: 223_000),
        ]
        stays.forEach(context.insert)
        entries.forEach(context.insert)
        try context.save()
        try LogbookFile.make(from: stays, vanEntries: entries, includePhotos: true).data
            .write(to: folder.appendingPathComponent("backup.json"))
        print("Version 1.0 logbook and backup written")
    }
}
