import Foundation
import SwiftData
import CoreLocation

/// One night in the van.
@Model
final class Stay {
    var date: Date
    var latitude: Double
    var longitude: Double
    var placeName: String
    var region: String
    var campTypeRaw: String
    /// Cost of the night in NZD. 0 means free.
    var cost: Double
    var facilitiesRaw: [String]
    /// 0 = not rated, 1...5 stars.
    var rating: Int
    var notes: String
    @Attribute(.externalStorage) var photoData: Data?
    var createdAt: Date

    init(
        date: Date = .now,
        latitude: Double = 0,
        longitude: Double = 0,
        placeName: String = "",
        region: String = "",
        campType: CampType = .freedom,
        cost: Double = 0,
        facilities: Set<Facility> = [],
        rating: Int = 0,
        notes: String = "",
        photoData: Data? = nil
    ) {
        self.date = date
        self.latitude = latitude
        self.longitude = longitude
        self.placeName = placeName
        self.region = region
        self.campTypeRaw = campType.rawValue
        self.cost = cost
        self.facilitiesRaw = facilities.map(\.rawValue).sorted()
        self.rating = rating
        self.notes = notes
        self.photoData = photoData
        self.createdAt = .now
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var hasLocation: Bool { latitude != 0 || longitude != 0 }

    var campType: CampType {
        get { CampType(rawValue: campTypeRaw) ?? .other }
        set { campTypeRaw = newValue.rawValue }
    }

    var facilities: Set<Facility> {
        get { Set(facilitiesRaw.compactMap(Facility.init(rawValue:))) }
        set { facilitiesRaw = newValue.map(\.rawValue).sorted() }
    }

    var displayName: String { placeName.isEmpty ? "Unnamed spot" : placeName }

    var day: Date { Calendar.current.startOfDay(for: date) }

    var regionOrUnknown: String { region.isEmpty ? "Unknown" : region }
}

enum CampType: String, CaseIterable, Identifiable, Codable {
    case freedom, doc, holidayPark, privateLand, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .freedom: "Freedom camping"
        case .doc: "DOC campsite"
        case .holidayPark: "Holiday park"
        case .privateLand: "Private / farm stay"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .freedom: "moon.stars.fill"
        case .doc: "tree.fill"
        case .holidayPark: "tent.fill"
        case .privateLand: "house.fill"
        case .other: "mappin"
        }
    }
}

enum Facility: String, CaseIterable, Identifiable, Codable {
    case toilet, shower, drinkingWater, dumpStation, power, wifi, kitchen, laundry, rubbish, petFriendly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .toilet: "Toilet"
        case .shower: "Shower"
        case .drinkingWater: "Water"
        case .dumpStation: "Dump station"
        case .power: "Power"
        case .wifi: "Wi-Fi"
        case .kitchen: "Kitchen"
        case .laundry: "Laundry"
        case .rubbish: "Rubbish bins"
        case .petFriendly: "Pets OK"
        }
    }

    var symbol: String {
        switch self {
        case .toilet: "toilet"
        case .shower: "shower"
        case .drinkingWater: "drop.fill"
        case .dumpStation: "arrow.down.to.line"
        case .power: "bolt.fill"
        case .wifi: "wifi"
        case .kitchen: "fork.knife"
        case .laundry: "washer"
        case .rubbish: "trash"
        case .petFriendly: "pawprint.fill"
        }
    }
}

enum Money {
    static func nzd(_ value: Double) -> String {
        value == 0 ? "Free" : value.formatted(.currency(code: "NZD"))
    }
}
