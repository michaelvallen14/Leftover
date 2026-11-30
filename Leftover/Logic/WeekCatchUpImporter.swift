import Foundation
import SwiftData

/// Reads bank history screenshots and adds the chosen payments from earlier
/// this week.
struct WeekCatchUpImporter {
    let context: ModelContext
    /// Row by row, so each amount stays next to its payment.
    var recognizer: ScreenshotTextRecognizing = VisionTextRecognizer(groupsRows: true)
    let extractor: HistoryExtracting
    var now: () -> Date = { .now }

    /// What reading found, and how many screenshots couldn't be read.
    struct Result: Equatable {
        let candidates: [WeekCatchUp.Candidate]
        let unreadScreenshots: Int
    }

    /// Text is recognised on the phone; only that text goes to the extractor,
    /// a few screenshots per request (see `WeekCatchUp.batches`), all at once.
    /// One failed batch doesn't lose the others.
    func read(images: [Data], progress: @escaping @MainActor (Int, Int) -> Void = { _, _ in }) async throws -> Result {
        var pages: [String] = []
        for (index, image) in images.enumerated() {
            progress(index + 1, images.count)
            let lines = try await recognizer.recognizeText(in: image)
            if !lines.isEmpty { pages.append(lines.joined(separator: "\n")) }
        }
        guard !pages.isEmpty else { return Result(candidates: [], unreadScreenshots: 0) }

        let today = now()
        let extractor = self.extractor
        let batches = WeekCatchUp.batches(pageCount: pages.count)
        var items: [WeekCatchUp.HistoryItem] = []
        var readPages = Set<Int>()

        await withTaskGroup(of: (Range<Int>, [WeekCatchUp.HistoryItem]?).self) { group in
            for range in batches {
                let batch = Array(pages[range])
                group.addTask {
                    (range, try? await extractor.extractHistory(fromPages: batch, today: today))
                }
            }
            for await (range, found) in group {
                guard let found else { continue }
                items += found
                readPages.formUnion(range)
            }
        }
        // A screenshot is read if any batch it was in came back.
        let unread = pages.count - readPages.count
        if readPages.isEmpty { throw ClaudeAPI.APIError.unexpectedResponse }

        let weekStart = BudgetWeek(containing: today).start
        let saved = try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.date >= weekStart }))
        let candidates = WeekCatchUp.candidates(
            from: items,
            existing: saved.map { WeekCatchUp.Existing(amountCents: $0.amountCents, date: $0.date) },
            now: today
        )
        return Result(candidates: candidates, unreadScreenshots: unread)
    }

    /// Adds the payments the user kept ticked. They count toward the budget
    /// straight away (the user has checked them). A known merchant gets its
    /// category from the rules; the rest wait in To review for one.
    @discardableResult
    static func add(_ chosen: [WeekCatchUp.Candidate], context: ModelContext) throws -> Int {
        let rules = try CategoryReview(context: context).currentRules()
        for candidate in chosen {
            let transaction = Transaction(
                merchant: candidate.merchant,
                amountCents: candidate.amountCents,
                date: candidate.date,
                source: .manual,
                needsReview: false
            )
            transaction.category = rules.match(candidate.merchant)
            transaction.needsReview = transaction.category == nil
            context.insert(transaction)
        }
        try context.save()
        return chosen.count
    }
}
