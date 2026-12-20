import Foundation
import CoreLocation
import MapKit

struct NZRegion {
    let name: String
    let latitude: Double
    let longitude: Double
    /// Lowercased, accent-free fragments the geocoder may return for this region.
    let aliases: [String]
}

enum NZRegions {
    static let all: [NZRegion] = [
        NZRegion(name: "Northland", latitude: -35.6, longitude: 173.9, aliases: ["northland"]),
        NZRegion(name: "Auckland", latitude: -36.9, longitude: 174.8, aliases: ["auckland"]),
        NZRegion(name: "Waikato", latitude: -37.8, longitude: 175.4, aliases: ["waikato"]),
        NZRegion(name: "Bay of Plenty", latitude: -38.1, longitude: 176.7, aliases: ["bay of plenty"]),
        NZRegion(name: "Gisborne", latitude: -38.4, longitude: 177.9, aliases: ["gisborne", "tairawhiti"]),
        NZRegion(name: "Hawke's Bay", latitude: -39.5, longitude: 176.6, aliases: ["hawke"]),
        NZRegion(name: "Taranaki", latitude: -39.3, longitude: 174.3, aliases: ["taranaki"]),
        NZRegion(name: "Manawatū-Whanganui", latitude: -39.7, longitude: 175.6, aliases: ["manawatu", "whanganui", "wanganui"]),
        NZRegion(name: "Wellington", latitude: -41.1, longitude: 175.4, aliases: ["wellington"]),
        NZRegion(name: "Tasman", latitude: -41.4, longitude: 172.6, aliases: ["tasman"]),
        NZRegion(name: "Nelson", latitude: -41.3, longitude: 173.3, aliases: ["nelson"]),
        NZRegion(name: "Marlborough", latitude: -41.6, longitude: 173.6, aliases: ["marlborough"]),
        NZRegion(name: "West Coast", latitude: -42.4, longitude: 171.5, aliases: ["west coast"]),
        NZRegion(name: "Canterbury", latitude: -43.5, longitude: 171.7, aliases: ["canterbury"]),
        NZRegion(name: "Otago", latitude: -45.0, longitude: 169.6, aliases: ["otago"]),
        NZRegion(name: "Southland", latitude: -45.8, longitude: 168.0, aliases: ["southland"]),
    ]

    static var names: [String] { all.map(\.name) }

    static let overview = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: -41.0, longitude: 173.0),
        span: MKCoordinateSpan(latitudeDelta: 14, longitudeDelta: 14)
    )

    /// Rough offline guess: the region whose centre is closest. Good enough as a
    /// default you can correct; near borders it can be wrong.
    static func nearest(to c: CLLocationCoordinate2D) -> String {
        let scale = cos(c.latitude * .pi / 180)
        func distance(_ r: NZRegion) -> Double {
            let dLat = r.latitude - c.latitude
            let dLon = (r.longitude - c.longitude) * scale
            return dLat * dLat + dLon * dLon
        }
        return all.min { distance($0) < distance($1) }?.name ?? ""
    }

    /// Map a geocoder's administrative area (e.g. "Manawatu-Wanganui") to our list.
    static func match(_ administrativeArea: String) -> String? {
        let folded = administrativeArea.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        return all.first { region in region.aliases.contains { folded.contains($0) } }?.name
    }
}
