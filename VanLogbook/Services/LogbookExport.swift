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
    static func make(from stays: [Stay], includePhotos: Bool) throws -> LogbookFile {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let envelope = LogbookEnvelope(stays: stays.map { StayRecord($0, includePhoto: includePhotos) })
        return LogbookFile(data: try encoder.encode(envelope))
    }
}

/// Top level of the export file.
struct LogbookEnvelope: Codable {
    var app = "VanLogbook"
    var version = 1
    var exportedAt = Date.now
    var stays: [StayRecord]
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
        try context.save()
        return summary
    }

    private static func key(date: Date, latitude: Double, longitude: Double, name: String) -> String {
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return String(format: "%.0f|%.4f|%.4f|", day, latitude, longitude) + name.lowercased()
    }
}
