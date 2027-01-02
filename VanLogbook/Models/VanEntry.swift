import Foundation
import SwiftData
import CoreLocation
import SwiftUI

/// One cost or maintenance event for the van: a fuel fill, a service, a repair,
/// a WOF, an RUC licence, insurance/rego or anything else.
@Model
final class VanEntry {
    var date: Date
    var kindRaw: String
    /// NZD. For fuel, the total paid.
    var cost: Double
    /// Odometer reading in km, if known.
    var odometer: Int?
    var litres: Double?
    var pricePerLitre: Double?
    /// Filled to the top. Only full-to-full fills are used for L/100 km.
    var fullTank: Bool
    /// A fill-up before this one wasn't logged: the stretch ending here is left
    /// out of L/100 km instead of being counted with missing litres.
    var missedFillBefore: Bool = false
    var title: String
    var notes: String
    var placeName: String
    var latitude: Double
    var longitude: Double
    /// For a WOF: when the new warrant runs out.
    var wofExpiry: Date?
    /// For insurance & rego: when the rego runs out.
    var regoExpiry: Date?
    /// For self-containment: when the green warrant runs out.
    var selfContainedExpiry: Date?
    /// For RUC: the odometer reading the licence is valid to.
    var rucValidToKm: Int?
    /// Receipt or pump photo.
    @Attribute(.externalStorage) var photoData: Data?
    var createdAt: Date

    init(
        date: Date = .now,
        kind: VanEntryKind = .fuel,
        cost: Double = 0,
        odometer: Int? = nil,
        litres: Double? = nil,
        pricePerLitre: Double? = nil,
        fullTank: Bool = true,
        missedFillBefore: Bool = false,
        title: String = "",
        notes: String = "",
        placeName: String = "",
        latitude: Double = 0,
        longitude: Double = 0,
        wofExpiry: Date? = nil,
        regoExpiry: Date? = nil,
        selfContainedExpiry: Date? = nil,
        rucValidToKm: Int? = nil,
        photoData: Data? = nil
    ) {
        self.date = date
        self.kindRaw = kind.rawValue
        self.cost = cost
        self.odometer = odometer
        self.litres = litres
        self.pricePerLitre = pricePerLitre
        self.fullTank = fullTank
        self.missedFillBefore = missedFillBefore
        self.title = title
        self.notes = notes
        self.placeName = placeName
        self.latitude = latitude
        self.longitude = longitude
        self.wofExpiry = wofExpiry
        self.regoExpiry = regoExpiry
        self.selfContainedExpiry = selfContainedExpiry
        self.rucValidToKm = rucValidToKm
        self.photoData = photoData
        self.createdAt = .now
    }

    var kind: VanEntryKind {
        get { VanEntryKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var hasLocation: Bool { latitude != 0 || longitude != 0 }

    var day: Date { Calendar.current.startOfDay(for: date) }

    var displayTitle: String {
        if !title.isEmpty { return title }
        if kind == .fuel, let litres { return String(format: "%.1f L", litres) }
        return kind.label
    }
}

enum VanEntryKind: String, CaseIterable, Identifiable, Codable {
    case fuel, service, repair, wof, ruc, insurance, selfContainment, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fuel: String(localized: "Fuel")
        case .service: String(localized: "Service")
        case .repair: String(localized: "Repair / parts")
        case .wof: String(localized: "WOF")
        case .ruc: String(localized: "Road user charges")
        case .insurance: String(localized: "Insurance & rego")
        case .selfContainment: String(localized: "Self-containment")
        case .other: String(localized: "Other")
        }
    }

    var symbol: String {
        switch self {
        case .fuel: "fuelpump.fill"
        case .service: "wrench.and.screwdriver.fill"
        case .repair: "hammer.fill"
        case .wof: "checkmark.seal.fill"
        case .ruc: "road.lanes"
        case .insurance: "doc.text.fill"
        case .selfContainment: "toilet.fill"
        case .other: "ellipsis.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .fuel: .orange
        case .service: .blue
        case .repair: .red
        case .wof: .green
        case .ruc: .purple
        case .insurance: .teal
        case .selfContainment: .mint
        case .other: .gray
        }
    }
}

/// Numbers for the Van dashboard, worked out from all entries.
struct VanStats {
    let entries: [VanEntry]

    init(_ entries: [VanEntry]) {
        self.entries = entries.sorted { $0.date < $1.date }
    }

    var currentOdometer: Int? { entries.compactMap(\.odometer).max() }
    private var firstOdometer: Int? { entries.compactMap(\.odometer).min() }

    /// km covered between the lowest and highest odometer readings logged.
    var distance: Int? {
        guard let first = firstOdometer, let current = currentOdometer, current > first else { return nil }
        return current - first
    }

    var total: Double { entries.reduce(0) { $0 + $1.cost } }
    var fuelTotal: Double { entries.filter { $0.kind == .fuel }.reduce(0) { $0 + $1.cost } }

    var costPerKm: Double? { distance.map { total / Double($0) } }
    var fuelCostPerKm: Double? { distance.map { fuelTotal / Double($0) } }

    /// Full-to-full method: litres put in after one full fill up to and including
    /// the next full fill, divided by the km between them.
    var litresPer100km: Double? {
        let fills = entries
            .filter { $0.kind == .fuel && $0.odometer != nil && $0.litres != nil }
            .sorted { ($0.odometer ?? 0) < ($1.odometer ?? 0) }
        var litres = 0.0
        var km = 0
        var lastFull: Int?
        var since = 0.0
        for fill in fills {
            guard let odo = fill.odometer, let l = fill.litres else { continue }
            if fill.missedFillBefore {
                // Litres are missing for the stretch ending here: skip it and
                // start counting again from this fill if it's a full tank.
                lastFull = fill.fullTank ? odo : nil
                since = 0
                continue
            }
            if lastFull != nil { since += l }
            if fill.fullTank {
                if let start = lastFull, odo > start {
                    litres += since
                    km += odo - start
                }
                lastFull = odo
                since = 0
            }
        }
        return km > 0 ? litres / Double(km) * 100 : nil
    }

    var lastService: VanEntry? { entries.last { $0.kind == .service } }

    func nextServiceKm(interval: Int) -> Int? {
        lastService?.odometer.map { $0 + interval }
    }

    func nextServiceDate(months: Int) -> Date? {
        guard let last = lastService else { return nil }
        return Calendar.current.date(byAdding: .month, value: months, to: last.date)
    }

    var wofExpiry: Date? { entries.last { $0.kind == .wof && $0.wofExpiry != nil }?.wofExpiry }
    var regoExpiry: Date? { entries.last { $0.kind == .insurance && $0.regoExpiry != nil }?.regoExpiry }
    var selfContainedExpiry: Date? {
        entries.last { $0.kind == .selfContainment && $0.selfContainedExpiry != nil }?.selfContainedExpiry
    }
    var odometerReadings: [KmAlert.Reading] {
        entries.compactMap { entry in entry.odometer.map { KmAlert.Reading(date: entry.date, km: $0) } }
    }
    var rucValidToKm: Int? { entries.last { $0.kind == .ruc && $0.rucValidToKm != nil }?.rucValidToKm }
}
