import Foundation
import SwiftData
import Testing
@testable import Leftover

private let melbourne = TimeZone(identifier: "Australia/Melbourne")!
private let calendar = BudgetWeek.mondayCalendar(timeZone: melbourne)
private func date(_ d: Int, _ h: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h))!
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
        let found = try await importer.read(images: [Data([1])])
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
