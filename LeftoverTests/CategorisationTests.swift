import Foundation
import SwiftData
import Testing
@testable import Leftover

struct MerchantKeyTests {
    @Test("Store numbers, symbols and processor prefixes are dropped", arguments: [
        ("SQ *COLES 0832 CARLTON", "coles carlton"),
        ("Coles 0911 Carlton", "coles carlton"),
        ("McDonald's", "mcdonalds"),
        ("JB HI-FI", "jb hi fi"),
        ("Acme Pty Ltd", "acme"),
        ("1234", ""),
    ])
    func normalise(input: String, expected: String) {
        #expect(MerchantKey.make(input) == expected)
    }
}

struct CategoryRulesTests {
    @Test("Built-in merchants", arguments: [
        ("COLES 0832 CARLTON", CategoryID.groceries),
        ("UBER *EATS", .foodAndDrink),
        ("UBER *TRIP", .transport),
        ("NETFLIX.COM", .subscriptions),
        ("Chemist Warehouse Melbourne", .health),
        ("AGL SALES", .rentAndBills),
    ])
    func builtIn(merchant: String, expected: CategoryID) {
        #expect(CategoryRules().match(merchant) == expected)
    }

    @Test("Keywords match whole words only")
    func wholeWords() {
        #expect(CategoryRules().match("BPAY BILLER") == nil)   // not "bp"
        #expect(CategoryRules().match("Shellharbour Cafe") == nil) // not "shell"
    }

    @Test("A confirmed rule beats the built-in list")
    func userRuleWins() {
        let rules = CategoryRules(userRules: ["coles carlton": .other])
        #expect(rules.match("SQ *COLES 0832 CARLTON") == .other)
    }

    @Test("Unknown merchants have no rule")
    func unknown() {
        #expect(CategoryRules().match("Lune Croissanterie") == nil)
    }
}

struct ClaudeCategoryAPITests {
    @Test("Request sends merchant names only, with the category list as an enum")
    func requestBody() throws {
        let data = try ClaudeCategoryAPI.requestBody(for: ["Lune Croissanterie", "Bob's Barber"])
        let body = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(body["model"] as? String == "claude-opus-5-5")
        let messages = try #require(body["messages"] as? [[String: Any]])
        let content = try #require(messages.first?["content"] as? String)
        #expect(content.contains("Lune Croissanterie"))
        #expect(content.contains("Bob's Barber"))

        let outputConfig = try #require(body["output_config"] as? [String: Any])
        let format = try #require(outputConfig["format"] as? [String: Any])
        #expect(format["type"] as? String == "json_schema")
        let json = String(decoding: data, as: UTF8.self)
        for category in SpendingCategory.allCases {
            #expect(json.contains("\"\(category.rawValue)\""))
        }
    }

    private func response(text: String, stopReason: String = "end_turn") -> Data {
        let body: [String: Any] = [
            "stop_reason": stopReason,
            "content": [
                ["type": "thinking", "thinking": ""],
                ["type": "text", "text": text],
            ],
        ]
        return try! JSONSerialization.data(withJSONObject: body)
    }

    @Test("Suggestions map back to the input order")
    func parse() throws {
        let data = response(text: #"{"suggestions":[{"index":1,"category":"health"},{"index":0,"category":"food_drink"}]}"#)
        let result = try ClaudeCategoryAPI.parseSuggestions(from: data, merchantCount: 3)
        #expect(result == [.foodAndDrink, .health, nil])
    }

    @Test("Out-of-range indexes and unknown categories are ignored")
    func parseIgnoresJunk() throws {
        let data = response(text: #"{"suggestions":[{"index":7,"category":"health"},{"index":0,"category":"crypto"}]}"#)
        #expect(try ClaudeCategoryAPI.parseSuggestions(from: data, merchantCount: 1) == [nil])
    }

    @Test("A refusal is an error, not a suggestion")
    func refusal() {
        #expect(throws: ClaudeCategoryAPI.APIError.refused) {
            try ClaudeCategoryAPI.parseSuggestions(from: response(text: "", stopReason: "refusal"), merchantCount: 1)
        }
    }
}

/// A stand-in for the Claude API that records what it was asked.
@MainActor
final class FakeSuggester: CategorySuggesting {
    var answer: CategoryID?
    private(set) var askedAbout: [[String]] = []
    private(set) var offeredCategories: [CategoryInfo] = []

    init(answer: CategoryID?) { self.answer = answer }

    func suggestCategories(for merchants: [String], categories: [CategoryInfo]) async throws -> [CategoryID?] {
        askedAbout.append(merchants)
        offeredCategories = categories
        return merchants.map { _ in answer }
    }
}

@MainActor
struct CategoryFlowTests {
    private let container: ModelContainer
    private let clock = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        container = try SharedModelContainer.inMemory()
    }

    private var context: ModelContext { container.mainContext }

    private func tap(_ merchant: String, secondsLater: TimeInterval = 0) throws {
        try TransactionLogger(context: context, now: { clock.addingTimeInterval(secondsLater) })
            .logApplePayTap(merchant: merchant, amount: "12.00")
    }

    private func all() throws -> [Transaction] {
        try context.fetch(FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    @Test("A tap at a known merchant gets the rule category straight away")
    func ruleAtLogTime() throws {
        try tap("COLES 0832 CARLTON")
        let saved = try #require(try all().first)
        #expect(saved.category == .groceries)
        #expect(saved.needsReview)
    }

    @Test("An AI suggestion is stored as a suggestion, never as the category")
    func suggestionIsNotACategory() async throws {
        try tap("Lune Croissanterie")
        try await CategorySuggestionRefresher(context: context, suggester: FakeSuggester(answer: .foodAndDrink)).run()

        let saved = try #require(try all().first)
        #expect(saved.category == nil)
        #expect(saved.suggestedCategory == .foodAndDrink)
        #expect(saved.needsReview)
    }

    @Test("Only merchants without a rule are sent, each once")
    func onlyUnknownMerchantsAsked() async throws {
        try tap("Lune Croissanterie")
        try tap("LUNE CROISSANTERIE", secondsLater: 120)
        try tap("Coles Carlton", secondsLater: 240)
        let suggester = FakeSuggester(answer: .foodAndDrink)
        try await CategorySuggestionRefresher(context: context, suggester: suggester).run()

        #expect(suggester.askedAbout == [["Lune Croissanterie"]])
    }

    @Test("Accepting a suggestion confirms it and learns a rule for next time")
    func acceptLearnsRule() async throws {
        try tap("Lune Croissanterie")
        try await CategorySuggestionRefresher(context: context, suggester: FakeSuggester(answer: .foodAndDrink)).run()
        let first = try #require(try all().first)

        try CategoryReview(context: context).accept(first)
        #expect(first.category == .foodAndDrink)
        #expect(first.suggestedCategory == nil)
        #expect(!first.needsReview)

        try tap("LUNE CROISSANTERIE", secondsLater: 120)
        #expect(try all().last?.category == .foodAndDrink)
    }

    @Test("Changing the category overrides the suggestion and the rule")
    func changeCategory() async throws {
        try tap("Lune Croissanterie")
        try await CategorySuggestionRefresher(context: context, suggester: FakeSuggester(answer: .foodAndDrink)).run()
        let first = try #require(try all().first)

        try CategoryReview(context: context).confirm(first, as: .groceries)
        try tap("Lune Croissanterie", secondsLater: 120)
        #expect(try all().last?.category == .groceries)
    }

    @Test("Manual entries do not create rules")
    func manualDoesNotLearn() throws {
        try TransactionLogger(context: context).addManual(merchant: "Sam", amountCents: 2000, date: clock, category: .foodAndDrink)
        #expect(try context.fetchCount(FetchDescriptor<MerchantRule>()) == 0)
    }

    @Test("Without an API key, unknown merchants simply wait for you")
    func noSuggester() async throws {
        try tap("Lune Croissanterie")
        try await CategorySuggestionRefresher(context: context, suggester: nil).run()
        let saved = try #require(try all().first)
        #expect(saved.category == nil && saved.suggestedCategory == nil)
    }
}
