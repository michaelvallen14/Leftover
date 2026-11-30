import Foundation
import ImageIO
import Vision

/// Reads the text in an image.
protocol ScreenshotTextRecognizing {
    func recognizeText(in imageData: Data) async throws -> [String]
}

/// Apple's Vision text recognition. Runs on device: the image never leaves the phone.
struct VisionTextRecognizer: ScreenshotTextRecognizing {
    /// Rebuilds each row of the screen ("Zambrero   -$26.40") from where
    /// the text sits. Needed for transaction lists: Vision returns all the
    /// names first and all the amounts after, which loses which is which.
    var groupsRows = false

    func recognizeText(in imageData: Data) async throws -> [String] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false // keeps names and numbers as written
        let observations = try await request.perform(on: imageData)
        guard groupsRows else {
            return observations.compactMap { $0.topCandidates(1).first?.string }
        }
        let pieces = observations.compactMap { observation in
            observation.topCandidates(1).first.map { TextRows.Piece(text: $0.string, box: observation.boundingBox.cgRect) }
        }
        return TextRows.lines(from: pieces)
    }
}

/// Puts recognised text back into screen rows.
nonisolated enum TextRows {
    /// A piece of text and where it is, in Vision's 0 to 1 coordinates
    /// (origin at the bottom left, so a bigger y is higher up).
    struct Piece: Equatable, Sendable {
        let text: String
        let box: CGRect
    }

    /// Top to bottom; pieces whose middles sit at the same height (within
    /// half a line) form one row, read left to right, joined by "   ".
    static func lines(from pieces: [Piece]) -> [String] {
        var rows: [[Piece]] = []
        for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last?.first,
               abs(last.box.midY - piece.box.midY) < min(last.box.height, piece.box.height) * 0.5 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "   ")
        }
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
