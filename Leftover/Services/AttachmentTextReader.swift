import Foundation
import PDFKit
import UIKit

/// Reads the words in an email's attachments on the phone: a PDF's text,
/// or, for a scanned PDF or a photo of a receipt, Vision text recognition.
/// Nothing leaves the phone here.
struct AttachmentTextReader {
    /// Receipts are short; this keeps big attachments (catalogues) cheap.
    static let maxPages = 3

    var recognizer: ScreenshotTextRecognizing = VisionTextRecognizer(groupsRows: true)

    /// All readable text, attachments in order. Unreadable files are skipped.
    func text(of files: [Data]) async -> String {
        var parts: [String] = []
        for data in files {
            if let pdf = PDFDocument(data: data) {
                parts.append(await text(of: pdf))
            } else if let lines = try? await recognizer.recognizeText(in: data) {
                parts.append(lines.joined(separator: "\n"))
            }
        }
        return parts.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private func text(of pdf: PDFDocument) async -> String {
        let pages = (0..<min(pdf.pageCount, Self.maxPages)).compactMap { pdf.page(at: $0) }
        let typed = pages.compactMap(\.string).joined(separator: "\n")
        if typed.contains(where: \.isNumber) { return typed }

        // A scanned PDF has no text layer: draw each page and read the picture.
        var lines: [String] = []
        for page in pages {
            let image = page.thumbnail(of: CGSize(width: 1_600, height: 2_200), for: .mediaBox)
            if let png = image.pngData(), let read = try? await recognizer.recognizeText(in: png) {
                lines += read
            }
        }
        return lines.joined(separator: "\n")
    }
}
