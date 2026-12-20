import Foundation
import CoreLocation

/// Works out the NZ region (and a place-name suggestion) for a spot.
/// Online: asks Apple's geocoder. Offline: falls back to the nearest region centre.
enum RegionResolver {
    struct Result {
        var region: String
        var placeName: String?
        var fromGeocoder: Bool
    }

    static func resolve(_ location: CLLocation) async -> Result {
        let fallback = NZRegions.nearest(to: location.coordinate)
        do {
            let placemarks = try await CLGeocoder().reverseGeocodeLocation(location)
            if let placemark = placemarks.first {
                let region = placemark.administrativeArea.flatMap(NZRegions.match) ?? fallback
                let name = placemark.locality ?? placemark.subLocality ?? placemark.name
                return Result(region: region, placeName: name, fromGeocoder: true)
            }
        } catch {
            // No network or no result: use the offline guess.
        }
        return Result(region: fallback, placeName: nil, fromGeocoder: false)
    }
}
