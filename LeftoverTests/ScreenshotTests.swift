import Foundation
import SwiftData
import Testing
@testable import Leftover

private let melbourne = TimeZone(identifier: "Australia/Melbourne")!
private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = melbourne
    return calendar
}()

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

/// When the sample screenshots were taken.
private let capturedAt = date(2026, 11, 29, 0, 36)

struct TransferTextParserTests {
    private func parse(_ text: String, capturedAt: Date = capturedAt) -> TransferParseResult {
        TransferTextParser.parse(lines: ScreenshotFixtures.lines(text), capturedAt: capturedAt, calendar: calendar)
    }

    @Test("CommBank: a payee that wraps onto two lines is joined")
    func commBankBusiness() {
        #expect(parse(ScreenshotFixtures.commBankBusiness) == .transfer(ParsedTransfer(
            bank: .commBank, payee: "GOLDEN LOTUS MAHJONG PTY LTD", amountCents: 1_800, date: date(2026, 11, 28, 23, 25)
        )))
    }

    @Test("CommBank: payment to a person, despite recognition glitches")
    func commBankPerson() {
        #expect(parse(ScreenshotFixtures.commBankPerson) == .transfer(ParsedTransfer(
            bank: .commBank, payee: "Sam Taylor", amountCents: 2_750, date: date(2026, 11, 28, 17, 24)
        )))
    }

    @Test("CommBank: the screen straight after paying (\"Paid $… to …\")")
    func commBankPaid() {
        let expected = TransferParseResult.transfer(ParsedTransfer(
            bank: .commBank, payee: "Sunny Days Florist", amountCents: 18_000, date: date(2026, 11, 30, 11, 17)
        ))
        #expect(parse(ScreenshotFixtures.commBankPaid) == expected)
        // Vision sometimes keeps "Paid" and "to" on one line.
        let oneLine = ScreenshotFixtures.commBankPaid.replacingOccurrences(of: "Paid $180.00\nto sunny", with: "Paid $180.00 to sunny")
        #expect(parse(oneLine) == expected)
        // A long payee wrapping onto a second line.
        let wrapped = ScreenshotFixtures.commBankPaid.replacingOccurrences(of: "to sunny days florist\n", with: "to sunny days florist and\ngift shop\n")
        guard case .transfer(let parsed) = parse(wrapped) else { Issue.record("expected a transfer"); return }
        #expect(parsed.payee == "Sunny Days Florist And Gift Shop")
        // A PayID instead of a BSB and account also ends the payee.
        let payID = ScreenshotFixtures.commBankPaid.replacingOccurrences(of: "062000 12345678", with: "PayID sunny@example.com")
        guard case .transfer(let viaPayID) = parse(payID) else { Issue.record("expected a transfer"); return }
        #expect(viaPayID.payee == "Sunny Days Florist")
    }

    @Test("A CommBank or Revolut confirmation in an unknown layout goes to the fallback, not the bin")
    func unknownLayouts() {
        #expect(parse("Paid A$45 to\nsomeone new\nReceipt no: N1\n1 Dec 2026") == .unreadable(.commBank))
        #expect(parse("Revolut\nMoney sent\nTo: J NGUYEN\nA$21.00\nView details") == .unreadable(.revolut))
        #expect(parse("Revolut\nYou sent $21 to J Nguyen") == .unreadable(.revolut))
    }

    @Test("Revolut: skips the initials badge and works out the year")
    func revolut() {
        #expect(parse(ScreenshotFixtures.revolutWholeDollars) == .transfer(ParsedTransfer(
            bank: .revolut, payee: "J NGUYEN", amountCents: 2_100, date: date(2026, 11, 23, 15, 26)
        )))
        #expect(parse(ScreenshotFixtures.revolutMorning) == .transfer(ParsedTransfer(
            bank: .revolut, payee: "A PATEL", amountCents: 2_800, date: date(2026, 11, 23, 11, 58)
        )))
    }

    @Test("Revolut: a late-December transfer screenshotted in January belongs to last year")
    func revolutYearRollover() {
        let text = ScreenshotFixtures.revolutWholeDollars.replacingOccurrences(of: "23 Nov", with: "30 Dec")
        guard case .transfer(let parsed) = parse(text, capturedAt: date(2027, 1, 2, 9)) else {
            Issue.record("expected a transfer"); return
        }
        #expect(parsed.date == date(2026, 12, 30, 15, 26))
    }

    @Test("A transaction history list is not a transfer (and its +$50 is never read)")
    func historyList() {
        #expect(parse(ScreenshotFixtures.revolutHistoryList) == .notATransfer)
    }

    @Test("Unrelated screenshots are ignored")
    func unrelated() {
        #expect(parse("Messages\nSee you at 7?\n-$5 off coupon") == .notATransfer)
        #expect(parse("") == .notATransfer)
    }

    @Test("A transfer screen whose amount can't be read is flagged for the fallback")
    func unreadable() {
        let noAmount = ScreenshotFixtures.commBankPerson.replacingOccurrences(of: "-$27.50", with: "-$2?.5O")
        #expect(parse(noAmount) == .unreadable(.commBank))
    }
}

// MARK: - Scanner

/// Returns fixture text for fake image data (the data is the fixture's name).
private struct FakeRecognizer: ScreenshotTextRecognizing {
    func recognizeText(in imageData: Data) async throws -> [String] {
        let name = String(decoding: imageData, as: UTF8.self)
        let texts = [
            "commBankPerson": ScreenshotFixtures.commBankPerson,
            "commBankBusiness": ScreenshotFixtures.commBankBusiness,
            "revolut": ScreenshotFixtures.revolutWholeDollars,
            "history": ScreenshotFixtures.revolutHistoryList,
            "garbled": ScreenshotFixtures.commBankPerson.replacingOccurrences(of: "-$27.50", with: "-$2?.5O"),
        ]
        return ScreenshotFixtures.lines(texts[name.components(separatedBy: "#").first ?? ""] ?? "")
    }
}

@MainActor
private final class FakeExtractor: TransferExtracting {
    var result: ParsedTransfer?
    var error: Error?
    private(set) var receivedTexts: [String] = []

    func extractTransfer(fromText text: String, bank: TransferBank, capturedAt: Date) async throws -> ParsedTransfer? {
        receivedTexts.append(text)
        if let error { throw error }
        return result
    }
}

@MainActor
struct ScreenshotScannerTests {
    private let container: ModelContainer
    private let now = date(2026, 11, 29, 0, 40)

    init() throws {
        container = try SharedModelContainer.inMemory()
    }

    private var context: ModelContext { container.mainContext }

    private func scanner(extractor: TransferExtracting? = nil) -> ScreenshotScanner {
        ScreenshotScanner(context: context, recognizer: FakeRecognizer(), extractor: extractor,
                          now: { now }, calendar: calendar)
    }

    private func screenshot(_ name: String, takenAt: Date? = capturedAt) -> ScreenshotInput {
        ScreenshotInput(data: Data(name.utf8), capturedAt: takenAt)
    }

    private func transactions() throws -> [Transaction] {
        try context.fetch(FetchDescriptor<Transaction>())
    }

    @Test("A transfer is saved for review, as a screenshot transaction")
    func savesForReview() async throws {
        let summary = try await scanner().scan([screenshot("commBankPerson")])
        #expect(summary.added == 1)
        let saved = try #require(try transactions().first)
        #expect(saved.merchant == "Sam Taylor" && saved.amountCents == 2_750)
        #expect(saved.source == .screenshot && saved.needsReview)
    }

    @Test("The same screenshot twice is only processed once (same run or a later one)")
    func sameScreenshotTwice() async throws {
        let first = try await scanner().scan([screenshot("commBankPerson"), screenshot("commBankPerson")])
        let second = try await scanner().scan([screenshot("commBankPerson")])
        #expect(first.added == 1 && first.alreadySeen == 1)
        #expect(second.added == 0 && second.alreadySeen == 1)
        #expect(try transactions().count == 1)
    }

    @Test("A transfer already logged (same amount within ±1 day) is skipped")
    func existingTransaction() async throws {
        try TransactionLogger(context: context).addManual(merchant: "Sam", amountCents: 2_750, date: date(2026, 11, 28, 9))
        let summary = try await scanner().scan([screenshot("commBankPerson")])
        #expect(summary.duplicates == 1 && summary.added == 0)
        #expect(try transactions().count == 1)
    }

    @Test("The same amount more than a day apart is a different transfer")
    func sameAmountDifferentDay() async throws {
        try TransactionLogger(context: context).addManual(merchant: "Sam", amountCents: 2_750, date: date(2026, 11, 26, 9))
        #expect(try await scanner().scan([screenshot("commBankPerson")]).added == 1)
    }

    @Test("Screenshots older than 2 days are skipped")
    func tooOld() async throws {
        let summary = try await scanner().scan([screenshot("commBankPerson", takenAt: date(2026, 11, 26, 20))])
        #expect(summary.tooOld == 1 && summary.added == 0)
    }

    @Test("Non-transfer screenshots are ignored and never sent to the API")
    func ignoresOthers() async throws {
        let extractor = FakeExtractor()
        let summary = try await scanner(extractor: extractor).scan([screenshot("history"), screenshot("other")])
        #expect(summary.notTransfers == 2 && summary.added == 0)
        #expect(extractor.receivedTexts.isEmpty)
    }

    @Test("A screenshot that wasn't a transfer is read again next time, in case the reader has learnt it")
    func nonTransfersNotRemembered() async throws {
        _ = try await scanner().scan([screenshot("other")])
        let second = try await scanner().scan([screenshot("other")])
        #expect(second.notTransfers == 1 && second.alreadySeen == 0)
    }

    @Test("Only a matched screenshot that can't be parsed is sent, as text, to the fallback")
    func fallback() async throws {
        let extractor = FakeExtractor()
        extractor.result = ParsedTransfer(bank: .commBank, payee: "Sam Taylor", amountCents: 2_750, date: date(2026, 11, 28, 17, 24))
        let summary = try await scanner(extractor: extractor).scan([screenshot("garbled"), screenshot("revolut")])

        #expect(summary.added == 2)
        #expect(extractor.receivedTexts.count == 1)
        #expect(extractor.receivedTexts.first?.contains("Payment to Sam Taylor") == true)
        #expect(try transactions().allSatisfy(\.needsReview))
    }

    @Test("If the fallback request fails, the screenshot is tried again next time")
    func fallbackRetries() async throws {
        let extractor = FakeExtractor()
        extractor.error = URLError(.notConnectedToInternet)
        #expect(try await scanner(extractor: extractor).scan([screenshot("garbled")]).unreadable == 1)

        extractor.error = nil
        extractor.result = ParsedTransfer(bank: .commBank, payee: "Sam Taylor", amountCents: 2_750, date: date(2026, 11, 28, 17, 24))
        #expect(try await scanner(extractor: extractor).scan([screenshot("garbled")]).added == 1)
    }

    @Test("A saved person's full name replaces the bank's initial + surname")
    func usesSavedPerson() async throws {
        let dinner = Transaction(merchant: "Dinner", amountCents: 9_000, date: date(2026, 11, 20, 19), source: .manual, needsReview: false)
        context.insert(dinner)
        try SplitEditor(context: context).saveSplit(for: dinner, shares: [.init(name: "Jo Nguyen", amountCents: 3_000)])

        try await scanner().scan([screenshot("revolut")]) // bank shows "J NGUYEN"
        #expect(try transactions().contains { $0.merchant == "Jo Nguyen" && $0.source == .screenshot })
    }

    @Test("Correcting a payee once fixes it for the next screenshot")
    func learnsCorrection() async throws {
        try await scanner().scan([screenshot("revolut")])
        let first = try #require(try transactions().first)
        #expect(first.merchant == "J Nguyen")
        try TransactionLogger(context: context).update(first, merchant: "Jo Nguyen", amountCents: first.amountCents, date: first.date, category: nil)

        try context.delete(model: Transaction.self)
        try context.delete(model: ProcessedScreenshot.self)
        try await scanner().scan([screenshot("revolut#again")])
        #expect(try transactions().first?.merchant == "Jo Nguyen")
    }

    @Test("Unchecked screenshot transfers don't count toward the budget until reviewed")
    func budgetWaitsForReview() async throws {
        try await scanner().scan([screenshot("commBankPerson")])
        let entries = try transactions().map { $0.budgetEntry(CategoryCatalog()) }
        let summary = BudgetCalculator.summary(entries: entries, budgetCents: 85_000, now: now,
                                               calendar: BudgetWeek.mondayCalendar(timeZone: melbourne))
        #expect(summary.spentCents == 0)
    }
}

struct PayeeNameResolverTests {
    @Test("Initial + surname, merged or not, matches a saved full name", arguments: ["R OKAFOR", "ROKAFOR", "OKAFOR R", "rosa okafor"])
    func matchesSavedPerson(bankName: String) {
        #expect(PayeeNameResolver.resolve(bankName, corrections: [:], knownPeople: ["Sam Taylor", "Rosa Okafor"]) == "Rosa Okafor")
    }

    @Test("Two saved people who could match: no guessing")
    func ambiguous() {
        #expect(PayeeNameResolver.resolve("R OKAFOR", corrections: [:], knownPeople: ["Rosa Okafor", "Ruth Okafor"]) == "R Okafor")
    }

    @Test("A previous correction wins")
    func correction() {
        #expect(PayeeNameResolver.resolve("R OKAFOR", corrections: ["r okafor": "Rosa Okafor"], knownPeople: []) == "Rosa Okafor")
    }

    @Test("Unknown names are tidied, not invented")
    func tidy() {
        #expect(PayeeNameResolver.resolve("D MORALES", corrections: [:], knownPeople: ["Rosa Okafor"]) == "D Morales")
        #expect(PayeeNameResolver.resolve("Sam Taylor", corrections: [:], knownPeople: []) == "Sam Taylor")
    }
}

struct ClaudeTransferAPITests {
    @Test("Fallback request sends the recognised text only")
    func requestBody() throws {
        let data = try ClaudeTransferAPI.requestBody(text: "Payment to Sam Taylor\n-$2?.5O", bank: .commBank, capturedAt: capturedAt)
        let json = String(decoding: data, as: UTF8.self)
        #expect(json.contains("Payment to Sam Taylor"))
        #expect(!json.contains("\"image\""))
    }

    @Test("Fallback reply becomes a transfer; 'not a transfer' becomes nil")
    func parseReply() throws {
        func reply(_ payload: String) -> Data {
            try! JSONSerialization.data(withJSONObject: ["stop_reason": "end_turn", "content": [["type": "text", "text": payload]]])
        }
        let parsed = try ClaudeTransferAPI.parse(
            reply(#"{"is_transfer":true,"payee":"Sam Taylor","amount":"27.50","date":"2026-11-28 17:24"}"#),
            bank: .commBank, capturedAt: capturedAt, timeZone: melbourne
        )
        #expect(parsed == ParsedTransfer(bank: .commBank, payee: "Sam Taylor", amountCents: 2_750, date: date(2026, 11, 28, 17, 24)))

        let none = try ClaudeTransferAPI.parse(
            reply(#"{"is_transfer":false,"payee":"","amount":"","date":""}"#),
            bank: .commBank, capturedAt: capturedAt
        )
        #expect(none == nil)
    }
}

struct ScanReportTests {
    @Test("Says what was added and where to find it")
    func added() {
        var summary = ScreenshotScanner.Summary()
        summary.added = 2
        #expect(ScanReport.message(for: summary, screenshotCount: 10).contains("Added 2 transfers"))
        #expect(ScanReport.message(for: summary, screenshotCount: 10).contains("To review"))
    }

    @Test("When nothing is added, says why")
    func nothingAdded() {
        var summary = ScreenshotScanner.Summary()
        summary.notTransfers = 7
        summary.alreadySeen = 2
        summary.tooOld = 1
        let message = ScanReport.message(for: summary, screenshotCount: 10)
        #expect(message == "No new transfers in 10 screenshots: 7 aren't Revolut or CommBank transfer confirmations, 2 were already scanned, 1 is older than 2 days.")
    }

    @Test("No screenshots at all points at the automation setup")
    func noInput() {
        #expect(ScanReport.message(for: .init(), screenshotCount: 0).contains("Get Latest Screenshots"))
    }
}
