import Foundation
import ImageIO
import Vision

/// Reads the text in an image.
protocol ScreenshotTextRecognizing {
    func recognizeText(in imageData: Data) async throws -> [String]
}

/// Apple's Vision text recognition. Runs on device: the image never leaves the phone.
struct VisionTextRecognizer: ScreenshotTextRecognizing {
    func recognizeText(in imageData: Data) async throws -> [String] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false // keeps names and numbers as written
        let observations = try await request.perform(on: imageData)
        return observations.compactMap { $0.topCandidates(1).first?.string }
    }
}

/// When a screenshot was taken, from the EXIF data iOS writes into every screenshot.
nonisolated enum ScreenshotMetadata {
    static func captureDate(of imageData: Data, timeZone: TimeZone = .current) -> Date? {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let original = exif[kCGImagePropertyExifDateTimeOriginal] as? String
        else { return nil }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: original)
    }
}
