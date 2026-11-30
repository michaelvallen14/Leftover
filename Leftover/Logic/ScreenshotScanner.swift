import CryptoKit
import Foundation
import SwiftData

/// One screenshot handed over by the Shortcuts automation.
struct ScreenshotInput {
    let data: Data
    /// When it was taken (from EXIF). `nil` if unknown.
    let capturedAt: Date?

    init(data: Data, capturedAt: Date?) {
        self.data = data
        self.capturedAt = capturedAt
    }

    init(data: Data) {
        self.init(data: data, capturedAt: ScreenshotMetadata.captureDate(of: data))
    }

    /// Identifies the screenshot by its content, so it's only processed once.
    var contentHash: String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Turns transfer-confirmation screenshots into transactions waiting for review.
///
/// For each screenshot:
/// 1. Skip it if this exact screenshot was seen before, or it's over 2 days old.
/// 2. Read its text on device (Vision). Ignore anything that isn't a Revolut
///    or CommBank transfer confirmation; it never goes anywhere, and isn't
///    remembered, so a later version of the reader can look at it again.
/// 3. Parse payee, amount and date on device. Only if that fails for a
///    matched screenshot, send its TEXT (never the image) to the Claude API.
/// 4. Skip it if a transaction with the same amount exists within ±1 day.
/// 5. Otherwise save it with `needsReview = true`: a misread amount must never
///    reach the budget unchecked.
struct ScreenshotScanner {
    struct Summary: Equatable {
        var added = 0
        var alreadySeen = 0
        var tooOld = 0
        var notTransfers = 0
        var duplicates = 0
        var unreadable = 0
    }

    static let maxAge: TimeInterval = 2 * 86_400
    static let duplicateWindow: TimeInterval = 86_400

    let context: ModelContext
    let recognizer: ScreenshotTextRecognizing
    let extractor: TransferExtracting?
    var now: () -> Date = { .now }
    var calendar: Calendar = .current

    @discardableResult
    func scan(_ screenshots: [ScreenshotInput]) async throws -> Summary {
        var summary = Summary()
        var seenThisRun: Set<String> = []

        for screenshot in screenshots {
            let hash = screenshot.contentHash
            guard seenThisRun.insert(hash).inserted, try !alreadyProcessed(hash) else {
                summary.alreadySeen += 1
                continue
            }

            if let capturedAt = screenshot.capturedAt, now().timeIntervalSince(capturedAt) > Self.maxAge {
                markProcessed(hash)
                summary.tooOld += 1
                continue
            }

            let lines = try await recognizer.recognizeText(in: screenshot.data)
            let capturedAt = screenshot.capturedAt ?? now()
            let transfer: ParsedTransfer?

            switch TransferTextParser.parse(lines: lines, capturedAt: capturedAt, calendar: calendar) {
            case .notATransfer:
                // Not remembered: reading happens on the phone and is free,
                // and a newer version of the reader may recognise it.
                summary.notTransfers += 1
                continue
            case .transfer(let parsed):
                transfer = parsed
            case .unreadable(let bank):
                guard let extractor else {
                    markProcessed(hash)
                    summary.unreadable += 1
                    continue
                }
                do {
                    transfer = try await extractor.extractTransfer(
                        fromText: lines.joined(separator: "\n"), bank: bank, capturedAt: capturedAt
                    )
                } catch {
                    // Request failed (e.g. offline): NOT marked, so the next run tries again.
                    summary.unreadable += 1
                    continue
                }
                if transfer == nil {
                    markProcessed(hash) // Claude says it isn't a transfer
                    summary.notTransfers += 1
                    continue
                }
            }

            guard let transfer else { continue }
            markProcessed(hash)

            if try existsSimilar(to: transfer) {
                summary.duplicates += 1
                continue
            }
            context.insert(Transaction(
                merchant: try fullName(for: transfer.payee),
                amountCents: transfer.amountCents,
                date: transfer.date,
                source: .screenshot,
                needsReview: true,
                createdAt: now()
            ))
            summary.added += 1
        }

        try context.save()
        return summary
    }

    // MARK: - Helpers

    /// "R OKAFOR" -> "Rosa Okafor" when a correction or saved person says so.
    private func fullName(for bankName: String) throws -> String {
        let corrections = try context.fetch(FetchDescriptor<PayeeCorrection>())
        let people = try context.fetch(FetchDescriptor<Person>())
        return PayeeNameResolver.resolve(
            bankName,
            corrections: Dictionary(corrections.map { ($0.bankNameKey, $0.fullName) }, uniquingKeysWith: { latest, _ in latest }),
            knownPeople: people.map(\.name)
        )
    }

    private func alreadyProcessed(_ hash: String) throws -> Bool {
        try context.fetchCount(FetchDescriptor<ProcessedScreenshot>(predicate: #Predicate { $0.contentHash == hash })) > 0
    }

    private func markProcessed(_ hash: String) {
        context.insert(ProcessedScreenshot(contentHash: hash, processedAt: now()))
    }

    /// Already logged some other way (Apple Pay, manually, an earlier screenshot)?
    private func existsSimilar(to transfer: ParsedTransfer) throws -> Bool {
        let cents = transfer.amountCents
        let from = transfer.date.addingTimeInterval(-Self.duplicateWindow)
        let to = transfer.date.addingTimeInterval(Self.duplicateWindow)
        let descriptor = FetchDescriptor<Transaction>(predicate: #Predicate {
            $0.amountCents == cents && $0.date >= from && $0.date <= to
        })
        return try context.fetchCount(descriptor) > 0
    }
}
