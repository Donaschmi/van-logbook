import UIKit
import ImageIO
import CoreLocation

enum ImageTools {
    /// Shrinks a photo so the logbook stays small on the phone.
    static func downscaledJPEG(_ data: Data, maxDimension: CGFloat = 1600, quality: CGFloat = 0.75) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        return downscaledJPEG(image, maxDimension: maxDimension, quality: quality)
    }

    static func downscaledJPEG(_ image: UIImage, maxDimension: CGFloat = 1600, quality: CGFloat = 0.75) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxDimension / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}

/// Location and capture time read from a photo's EXIF, if it has them.
struct PhotoMetadata {
    var coordinate: CLLocationCoordinate2D?
    var date: Date?

    /// Must be called on the original file data: downscaling drops the metadata.
    init(data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else { return }

        if let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           var lat = (gps[kCGImagePropertyGPSLatitude] as? NSNumber)?.doubleValue,
           var lon = (gps[kCGImagePropertyGPSLongitude] as? NSNumber)?.doubleValue {
            if (gps[kCGImagePropertyGPSLatitudeRef] as? String) == "S" { lat = -lat }
            if (gps[kCGImagePropertyGPSLongitudeRef] as? String) == "W" { lon = -lon }
            if lat != 0 || lon != 0 {
                coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            }
        }

        if let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let raw = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
            date = formatter.date(from: raw)
        }
    }
}
