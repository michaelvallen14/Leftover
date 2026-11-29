import Foundation
import SwiftData

/// Reads bank history screenshots and adds the chosen payments from earlier
/// this week.
struct WeekCatchUpImporter {
    let context: ModelContext
    var recognizer: ScreenshotTextRecognizing = VisionTextRecognizer()
    let extractor: HistoryExtracting
    var now: () -> Date = { .now }

    /// Text is recognised on the phone; only that text goes to the extractor.
    func read(images: [Data]) async throws -> [WeekCatchUp.Candidate] {
        var pages: [String] = []
        for image in images {
            let lines = try await recognizer.recognizeText(in: image)
            if !lines.isEmpty { pages.append(lines.joined(separator: "\n")) }
        }
        guard !pages.isEmpty else { return [] }

        let today = now()
        let items = try await extractor.extractHistory(fromPages: pages, today: today)
        let weekStart = BudgetWeek(containing: today).start
        let saved = try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.date >= weekStart }))
        return WeekCatchUp.candidates(
            from: items,
            existing: saved.map { WeekCatchUp.Existing(amountCents: $0.amountCents, date: $0.date) },
            now: today
        )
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
