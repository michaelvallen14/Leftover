import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Leftover

private let melbourne = TimeZone(identifier: "Australia/Melbourne")!
private let calendar = BudgetWeek.mondayCalendar(timeZone: melbourne)
private func date(_ d: Int, _ h: Int = 12, _ m: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h, minute: m))!
}
// 2026-11-23 is a Monday. "Now" is Wednesday 25 Nov, 9 am.
private let now = date(25, 9)

private func item(_ merchant: String, _ cents: Int, _ day: Int?, out: Bool = true) -> WeekCatchUp.HistoryItem {
    WeekCatchUp.HistoryItem(merchant: merchant, amountCents: cents, date: day.map { date($0) }, outgoing: out)
}

struct WeekCatchUpTests {
    @Test("Keeps outgoing payments from Monday until today, oldest first")
    func keepsThisWeek() {
        let result = WeekCatchUp.candidates(from: [
            item("Lune", 850, 24),
            item("Coles", 4_210, 23),
            item("Salary", 250_000, 24, out: false), // money in
            item("Last week", 1_000, 22),              // Sunday before
            item("No date", 500, nil),
            item("Tomorrow?", 700, 26),
        ], existing: [], now: now, calendar: calendar)
        #expect(result.map(\.merchant) == ["Coles", "Lune"])
    }

    @Test("Today's payments count even before noon")
    func todayCounts() {
        let result = WeekCatchUp.candidates(from: [item("Cafe", 600, 25)], existing: [], now: now, calendar: calendar)
        #expect(result.count == 1)
        #expect(result[0].date <= now)
    }

    @Test("The same line on two overlapping screenshots is offered once")
    func overlapping() {
        let result = WeekCatchUp.candidates(from: [item("COLES 0832", 4_210, 23), item("Coles 0832", 4_210, 23)],
                                            existing: [], now: now, calendar: calendar)
        #expect(result.count == 1)
    }

    @Test("Something already logged within a day is marked, not hidden")
    func alreadyLogged() {
        let result = WeekCatchUp.candidates(
            from: [item("Lune", 850, 24), item("Coles", 4_210, 23)],
            existing: [WeekCatchUp.Existing(amountCents: 850, date: date(25, 8))],
            now: now, calendar: calendar
        )
        #expect(result.first { $0.merchant == "Lune" }?.alreadyLogged == true)
        #expect(result.first { $0.merchant == "Coles" }?.alreadyLogged == false)
    }

    @Test("Worth offering from Tuesday; not on Monday")
    func offering() {
        #expect(!WeekCatchUp.isWorthOffering(now: date(23, 18), calendar: calendar))
        #expect(WeekCatchUp.isWorthOffering(now: date(25), calendar: calendar))
    }
}

struct ClaudeHistoryAPITests {
    private func reply(_ json: String) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["stop_reason": "end_turn", "content": [["type": "text", "text": json]]])
    }

    @Test("Parses lines, drops ones without a merchant or amount")
    func parses() throws {
        let data = try reply(#"{"transactions":[{"merchant":"Lune","amount":"8.50","date":"2026-11-24","direction":"out"},{"merchant":"Pay","amount":"2500.00","date":"2026-11-24","direction":"in"},{"merchant":"","amount":"3","date":"","direction":"out"},{"merchant":"Odd","amount":"n/a","date":"","direction":"out"}]}"#)
        let items = try ClaudeHistoryAPI.parse(data, timeZone: melbourne)
        #expect(items.count == 2)
        #expect(items[0] == WeekCatchUp.HistoryItem(merchant: "Lune", amountCents: 850, date: date(24), outgoing: true))
        #expect(items[1].outgoing == false)
    }

    @Test("Uses the time shown on the screenshot; noon only when there's none")
    func times() throws {
        let data = try reply(#"{"transactions":[{"merchant":"Corner Dumplings","amount":"25.90","date":"2026-11-24","time":"16:57","direction":"out"},{"merchant":"Taco Shed","amount":"26.40","date":"2026-11-24","time":"","direction":"out"},{"merchant":"Odd","amount":"5","date":"2026-11-24","time":"25:99","direction":"out"}]}"#)
        let items = try ClaudeHistoryAPI.parse(data, timeZone: melbourne)
        #expect(items[0].date == date(24, 16, 57))
        #expect(items[1].date == date(24))
        #expect(items[2].date == date(24))
    }

    @Test("The request tells the model today's date and sends only text")
    func request() throws {
        let body = try ClaudeHistoryAPI.requestBody(pages: ["COLES 42.10"], today: now, timeZone: melbourne)
        let json = String(decoding: body, as: UTF8.self)
        #expect(json.contains("Wednesday, 2026-11-25"))
        #expect(json.contains("COLES 42.10"))
        #expect(!json.contains("image"))
    }
}

private struct FakeRecognizer: ScreenshotTextRecognizing {
    func recognizeText(in imageData: Data) async throws -> [String] { ["some text"] }
}

private struct FakeHistory: HistoryExtracting {
    let items: [WeekCatchUp.HistoryItem]
    func extractHistory(fromPages pages: [String], today: Date) async throws -> [WeekCatchUp.HistoryItem] { items }
}

@MainActor
struct WeekCatchUpImporterTests {
    @Test("Added payments count toward the budget; unknown merchants wait for a category")
    func adds() async throws {
        let container = try SharedModelContainer.inMemory()
        let context = container.mainContext
        let importer = WeekCatchUpImporter(
            context: context, recognizer: FakeRecognizer(),
            extractor: FakeHistory(items: [item("COLES 0832 CARLTON", 4_210, 23), item("Rosa Okafor", 2_000, 24)]),
            now: { now }
        )
        let found = try await importer.read(images: [Data([1])]).candidates
        #expect(found.count == 2)
        try WeekCatchUpImporter.add(found, context: context)

        let saved = try context.fetch(FetchDescriptor<Transaction>())
        let coles = try #require(saved.first { $0.merchant.hasPrefix("COLES") })
        let rosa = try #require(saved.first { $0.merchant == "Rosa Okafor" })
        #expect(coles.category == .groceries && !coles.needsReview)
        #expect(rosa.category == nil && rosa.needsReview)

        let summary = BudgetCalculator.summary(entries: saved.map { $0.budgetEntry(CategoryCatalog()) },
                                               budgetCents: 85_000, now: now, calendar: calendar)
        #expect(summary.spentCents == 6_210)
    }
}

struct BatchTests {
    @Test("3 per request, each repeating the last of the one before")
    func batches() {
        #expect(WeekCatchUp.batches(pageCount: 8) == [0..<3, 2..<5, 4..<7, 6..<8])
        #expect(WeekCatchUp.batches(pageCount: 3) == [0..<3])
        #expect(WeekCatchUp.batches(pageCount: 1) == [0..<1])
        #expect(WeekCatchUp.batches(pageCount: 0).isEmpty)
    }

    @Test("Every screenshot is in at least one batch, and no batch is too big")
    func coverage() {
        for count in 1...20 {
            let batches = WeekCatchUp.batches(pageCount: count)
            #expect(Set(batches.flatMap { Array($0) }) == Set(0..<count))
            #expect(batches.allSatisfy { $0.count <= 3 })
        }
    }
}

/// Fails for any batch containing screenshot text "bad".
private final class FlakyHistory: HistoryExtracting, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls = 0
    var calls: Int { lock.withLock { _calls } }
    func extractHistory(fromPages pages: [String], today: Date) async throws -> [WeekCatchUp.HistoryItem] {
        lock.withLock { _calls += 1 }
        if pages.contains("bad") { throw ClaudeAPI.APIError.unexpectedResponse }
        return pages.map { WeekCatchUp.HistoryItem(merchant: "Shop \($0)", amountCents: 1_000, date: date(24), outgoing: true) }
    }
}

private struct PageRecognizer: ScreenshotTextRecognizing {
    func recognizeText(in imageData: Data) async throws -> [String] { [String(decoding: imageData, as: UTF8.self)] }
}

@MainActor
struct BatchedImportTests {
    @Test("8 screenshots go in 4 small requests, not one big one")
    func eightScreenshots() async throws {
        let container = try SharedModelContainer.inMemory() // kept alive for the whole test
        let context = container.mainContext
        let history = FlakyHistory()
        let importer = WeekCatchUpImporter(context: context, recognizer: PageRecognizer(), extractor: history, now: { now })
        let pages = (1...8).map { Data("p\($0)".utf8) }
        let result = try await importer.read(images: pages)
        #expect(history.calls == 4)
        #expect(result.candidates.count == 8) // overlap repeats removed
        #expect(result.unreadScreenshots == 0)
    }

    @Test("A failed batch doesn't lose the rest, and is reported")
    func partialFailure() async throws {
        let container = try SharedModelContainer.inMemory() // kept alive for the whole test
        let context = container.mainContext
        let importer = WeekCatchUpImporter(context: context, recognizer: PageRecognizer(), extractor: FlakyHistory(), now: { now })
        // Pages: p1 p2 p3 p4 bad p6 -> batches [p1 p2 p3] [p3 p4 bad] [bad p6]
        let pages = ["p1", "p2", "p3", "p4", "bad", "p6"].map { Data($0.utf8) }
        let result = try await importer.read(images: pages)
        #expect(result.candidates.map(\.merchant).sorted() == ["Shop p1", "Shop p2", "Shop p3"])
        #expect(result.unreadScreenshots == 3) // p4, bad and p6 were only in failed batches
    }
}

struct TextRowsTests {
    /// A piece at `y` (0 bottom, 1 top), starting at `x`, one line tall.
    private func piece(_ text: String, x: Double, y: Double) -> TextRows.Piece {
        TextRows.Piece(text: text, box: CGRect(x: x, y: y - 0.006, width: 0.3, height: 0.012))
    }

    @Test("Names and amounts that Vision returns separately are put back on their rows")
    func rebuildsRows() {
        // Vision's order: every name, then every amount.
        let pieces = [
            piece("Today", x: 0.04, y: 0.67),
            piece("Corner Dumplings", x: 0.22, y: 0.61),
            piece("4:57 pm", x: 0.22, y: 0.585),
            piece("Alex Rivera", x: 0.22, y: 0.53),
            piece("Taco Shed", x: 0.22, y: 0.42),
            piece("+$17.70", x: 0.82, y: 0.668),
            piece("-$25.90", x: 0.76, y: 0.612),
            piece("+$50", x: 0.82, y: 0.531),
            piece("-$26.40", x: 0.76, y: 0.419),
        ]
        #expect(TextRows.lines(from: pieces) == [
            "Today   +$17.70",
            "Corner Dumplings   -$25.90",
            "4:57 pm",
            "Alex Rivera   +$50",
            "Taco Shed   -$26.40",
        ])
    }

    @Test("Claude is told a date header's total is not a payment, and to skip reverted ones")
    func promptRules() {
        #expect(ClaudeHistoryAPI.systemPrompt.contains("day's total"))
        #expect(ClaudeHistoryAPI.systemPrompt.contains("reverted"))
    }
}
