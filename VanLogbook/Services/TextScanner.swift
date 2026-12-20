import UIKit
import Vision

/// On-device text recognition (Vision). Works offline and on a free Apple ID.
enum TextScanner {
    /// Recognised lines, roughly top-to-bottom, left-to-right.
    static func lines(in image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["en-NZ", "en-US"]
            try VNImageRequestHandler(cgImage: cgImage, orientation: orientation).perform([request])
            let observations = request.results ?? []
            let sorted = observations.sorted { a, b in
                // Vision's origin is bottom-left, so a larger y is higher up.
                if abs(a.boundingBox.midY - b.boundingBox.midY) > 0.02 {
                    return a.boundingBox.midY > b.boundingBox.midY
                }
                return a.boundingBox.minX < b.boundingBox.minX
            }
            return sorted.compactMap { $0.topCandidates(1).first?.string }
        }.value
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
