import Foundation
import SwiftData
import CoreTransferable
import UniformTypeIdentifiers

/// Plain, stable JSON shape for each night. This is what a later Jekyll /
/// PolarSteps export, or a re-import after reinstalling, will read.
struct StayRecord: Codable {
    var date: Date
    var latitude: Double?
    var longitude: Double?
    var placeName: String
    var region: String
    var campType: String
    var cost: Double
    var currency: String
    var facilities: [String]
    var rating: Int
    var notes: String
    var photoJPEGBase64: String?

    init(_ stay: Stay, includePhoto: Bool) {
        date = stay.date
        latitude = stay.hasLocation ? stay.latitude : nil
        longitude = stay.hasLocation ? stay.longitude : nil
        placeName = stay.placeName
        region = stay.region
        campType = stay.campTypeRaw
        cost = stay.cost
        currency = "NZD"
        facilities = stay.facilitiesRaw
        rating = stay.rating
        notes = stay.notes
        photoJPEGBase64 = includePhoto ? stay.photoData?.base64EncodedString() : nil
    }
}

struct LogbookFile: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { file in file.data }
            .suggestedFileName("van-logbook.json")
    }

    @MainActor
    static func make(from stays: [Stay], vanEntries: [VanEntry], expenses: [Expense], includePhotos: Bool) throws -> LogbookFile {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let envelope = LogbookEnvelope(
            stays: stays.map { StayRecord($0, includePhoto: includePhotos) },
            vanEntries: vanEntries.map { VanEntryRecord($0, includePhoto: includePhotos) },
            expenses: expenses.map(ExpenseRecord.init)
        )
        return LogbookFile(data: try encoder.encode(envelope))
    }
}

/// Top level of the export file.
struct LogbookEnvelope: Codable {
    var app = "VanLogbook"
    var version = 3
    var exportedAt = Date.now
    var stays: [StayRecord]
    /// Added in version 2; missing in older files.
    var vanEntries: [VanEntryRecord]? = nil
    /// Added in version 3; missing in older files.
    var expenses: [ExpenseRecord]? = nil
}

/// JSON shape for an everyday cost.
struct ExpenseRecord: Codable {
    var date: Date
    var category: String
    var cost: Double
    var currency = "NZD"
    var title: String
    var notes: String

    init(_ e: Expense) {
        date = e.date
        category = e.categoryRaw
        cost = e.cost
        title = e.title
        notes = e.notes
    }

    func makeExpense() -> Expense {
        Expense(date: date, category: ExpenseCategory(rawValue: category) ?? .other, cost: cost, title: title, notes: notes)
    }
}

/// JSON shape for a van cost entry.
struct VanEntryRecord: Codable {
    var date: Date
    var kind: String
    var cost: Double
    var currency = "NZD"
    var odometer: Int?
    var litres: Double?
    var pricePerLitre: Double?
    var fullTank: Bool
    /// Added after version 2 files were first written; missing in older backups.
    var missedFillBefore: Bool?
    var title: String
    var notes: String
    var placeName: String
    var latitude: Double?
    var longitude: Double?
    var wofExpiry: Date?
    /// Missing in backups written before rego had an expiry date.
    var regoExpiry: Date?
    /// Missing in backups written before version 3.
    var selfContainedExpiry: Date?
    var rucValidToKm: Int?
    var photoJPEGBase64: String?

    init(_ e: VanEntry, includePhoto: Bool) {
        date = e.date
        kind = e.kindRaw
        cost = e.cost
        odometer = e.odometer
        litres = e.litres
        pricePerLitre = e.pricePerLitre
        fullTank = e.fullTank
        missedFillBefore = e.missedFillBefore
        title = e.title
        notes = e.notes
        placeName = e.placeName
        latitude = e.hasLocation ? e.latitude : nil
        longitude = e.hasLocation ? e.longitude : nil
        wofExpiry = e.wofExpiry
        regoExpiry = e.regoExpiry
        selfContainedExpiry = e.selfContainedExpiry
        rucValidToKm = e.rucValidToKm
        photoJPEGBase64 = includePhoto ? e.photoData?.base64EncodedString() : nil
    }

    func makeEntry() -> VanEntry {
        VanEntry(
            date: date,
            kind: VanEntryKind(rawValue: kind) ?? .other,
            cost: cost,
            odometer: odometer,
            litres: litres,
            pricePerLitre: pricePerLitre,
            fullTank: fullTank,
            missedFillBefore: missedFillBefore ?? false,
            title: title,
            notes: notes,
            placeName: placeName,
            latitude: latitude ?? 0,
            longitude: longitude ?? 0,
            wofExpiry: wofExpiry,
            regoExpiry: regoExpiry,
            selfContainedExpiry: selfContainedExpiry,
            rucValidToKm: rucValidToKm,
            photoData: photoJPEGBase64.flatMap { Data(base64Encoded: $0) }
        )
    }
}

extension StayRecord {
    func makeStay() -> Stay {
        let stay = Stay(
            date: date,
            latitude: latitude ?? 0,
            longitude: longitude ?? 0,
            placeName: placeName,
            region: region,
            campType: CampType(rawValue: campType) ?? .other,
            cost: cost,
            facilities: Set(facilities.compactMap(Facility.init(rawValue:))),
            rating: rating,
            notes: notes,
            photoData: photoJPEGBase64.flatMap { Data(base64Encoded: $0) }
        )
        return stay
    }
}

/// Restores an export file. Nights already in the logbook (same day, same spot,
/// same name) are skipped, so importing the same backup twice is harmless.
enum LogbookImport {
    struct Summary {
        var added = 0
        var skipped = 0
    }

    @MainActor
    static func restore(from url: URL, into context: ModelContext) throws -> Summary {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let envelope = try decoder.decode(LogbookEnvelope.self, from: Data(contentsOf: url))

        let existing = try context.fetch(FetchDescriptor<Stay>())
        var seen = Set(existing.map { key(date: $0.date, latitude: $0.latitude, longitude: $0.longitude, name: $0.placeName) })
        var summary = Summary()
        for record in envelope.stays {
            let k = key(date: record.date, latitude: record.latitude ?? 0, longitude: record.longitude ?? 0, name: record.placeName)
            if seen.contains(k) {
                summary.skipped += 1
                continue
            }
            context.insert(record.makeStay())
            seen.insert(k)
            summary.added += 1
        }

        let existingVan = try context.fetch(FetchDescriptor<VanEntry>())
        var seenVan = Set(existingVan.map { vanKey(date: $0.date, kind: $0.kindRaw, cost: $0.cost, odometer: $0.odometer) })
        for record in envelope.vanEntries ?? [] {
            let k = vanKey(date: record.date, kind: record.kind, cost: record.cost, odometer: record.odometer)
            if seenVan.contains(k) {
                summary.skipped += 1
                continue
            }
            context.insert(record.makeEntry())
            seenVan.insert(k)
            summary.added += 1
        }

        // Two equal costs on one day are common (two coffees), so count them
        // instead of only checking whether one is there.
        var unmatched = Dictionary(grouping: try context.fetch(FetchDescriptor<Expense>())) {
            expenseKey(date: $0.date, category: $0.categoryRaw, cost: $0.cost, title: $0.title)
        }.mapValues(\.count)
        for record in envelope.expenses ?? [] {
            let k = expenseKey(date: record.date, category: record.category, cost: record.cost, title: record.title)
            if let count = unmatched[k], count > 0 {
                unmatched[k] = count - 1
                summary.skipped += 1
                continue
            }
            context.insert(record.makeExpense())
            summary.added += 1
        }
        try context.save()
        return summary
    }

    private static func expenseKey(date: Date, category: String, cost: Double, title: String) -> String {
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return String(format: "%.0f|%.2f|", day, cost) + "\(category)|\(title.lowercased())"
    }

    private static func vanKey(date: Date, kind: String, cost: Double, odometer: Int?) -> String {
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return String(format: "%.0f|%.2f|", day, cost) + "\(kind)|\(odometer ?? -1)"
    }

    private static func key(date: Date, latitude: Double, longitude: Double, name: String) -> String {
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return String(format: "%.0f|%.4f|%.4f|", day, latitude, longitude) + name.lowercased()
    }
}
