import Foundation
import SwiftData
import Testing
import UIKit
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

/// Made-up shops and orders only.
private enum Emails {
    static let order = ReceiptEmail(subject: "Your Threadline order #48213 is confirmed", body: """
    <html><head><style>.x{color:red}</style></head><body>
    <p>Hi there,</p><p>Thanks for shopping with Threadline!</p>
    <table><tr><td>Linen shirt</td><td>&#36;49.95</td></tr>
    <tr><td>Shipping</td><td>$10.00</td></tr>
    <tr><td><b>Total</b></td><td><b>$59.95 AUD</b></td></tr></table>
    </body></html>
    """)
    static let shipped = ReceiptEmail(subject: "Your Threadline order has shipped", body: "Order #48213 total $59.95 is on its way.")
    static let promo = ReceiptEmail(subject: "Summer SALE: 40% off everything", body: "Order now. Dresses from $29.")
    static let chat = ReceiptEmail(subject: "Dinner Friday?", body: "Are you free at 7? Bring the board game.")
    static let noAmount = ReceiptEmail(subject: "Your order", body: "We received your order and will email you when it's ready.")
}

struct ReceiptEmailFilterTests {
    @Test("A real-looking receipt passes; shipping updates, promos and chats don't")
    func filter() {
        #expect(ReceiptEmailFilter.looksLikeReceipt(Emails.order))
        #expect(!ReceiptEmailFilter.looksLikeReceipt(Emails.shipped))
        #expect(!ReceiptEmailFilter.looksLikeReceipt(Emails.promo))
        #expect(!ReceiptEmailFilter.looksLikeReceipt(Emails.chat))
        #expect(!ReceiptEmailFilter.looksLikeReceipt(Emails.noAmount))
        // Works with no subject at all (Shortcuts may only pass the body).
        #expect(ReceiptEmailFilter.looksLikeReceipt(ReceiptEmail(body: "Tax invoice\nTotal paid: A$23.40")))
    }

    @Test("HTML is turned into plain lines, without styles, and capped")
    func plainText() {
        let text = ReceiptEmailFilter.plainText(Emails.order.body)
        #expect(text.contains("Thanks for shopping with Threadline!"))
        #expect(text.contains("$49.95") && text.contains("Total"))
        #expect(!text.contains("<") && !text.contains("color:red"))
        #expect(ReceiptEmailFilter.plainText(String(repeating: "a ", count: 20_000)).count == ReceiptEmailFilter.maxCharacters)
    }
}

struct ClaudeReceiptAPITests {
    private func reply(_ payload: String) -> Data {
        try! JSONSerialization.data(withJSONObject: ["stop_reason": "end_turn", "content": [["type": "text", "text": payload]]])
    }

    @Test("The request carries the email's text, not its HTML")
    func requestBody() throws {
        let json = String(decoding: try ClaudeReceiptAPI.requestBody(email: Emails.order, receivedAt: date(2026, 12, 1, 14)), as: UTF8.self)
        #expect(json.contains("Threadline") && json.contains("59.95"))
        #expect(!json.contains("<table>"))
    }

    @Test("A receipt reply becomes a purchase; a far-off date falls back to when the email arrived")
    func parse() throws {
        let received = date(2026, 12, 1, 14)
        let parsed = try ClaudeReceiptAPI.parse(
            reply(#"{"is_receipt":true,"merchant":"Threadline","total":"$59.95","date":"2026-12-01 13:52"}"#),
            receivedAt: received, timeZone: melbourne
        )
        #expect(parsed == ParsedReceipt(merchant: "Threadline", amountCents: 5_995, date: date(2026, 12, 1, 13, 52)))

        let oldDate = try ClaudeReceiptAPI.parse(
            reply(#"{"is_receipt":true,"merchant":"Threadline","total":"59.95","date":"2025-03-02 10:00"}"#),
            receivedAt: received, timeZone: melbourne
        )
        #expect(oldDate?.date == received)

        let none = try ClaudeReceiptAPI.parse(
            reply(#"{"is_receipt":false,"merchant":"","total":"","date":""}"#), receivedAt: received
        )
        #expect(none == nil)
    }
}

private final class FakeReceiptReader: ReceiptExtracting {
    var result: ParsedReceipt?
    var fails = false
    private(set) var calls = 0

    init(_ result: ParsedReceipt?) { self.result = result }

    func extractReceipt(from email: ReceiptEmail, receivedAt: Date) async throws -> ParsedReceipt? {
        calls += 1
        if fails { throw URLError(.notConnectedToInternet) }
        return result
    }
}

@MainActor
struct ReceiptEmailImporterTests {
    private let container: ModelContainer
    private let now = date(2026, 12, 1, 14)

    init() throws {
        container = try SharedModelContainer.inMemory()
    }

    private var context: ModelContext { container.mainContext }

    private func importer(_ reader: ReceiptExtracting?) -> ReceiptEmailImporter {
        ReceiptEmailImporter(context: context, extractor: reader, now: { now })
    }

    private func transactions() throws -> [Transaction] {
        try context.fetch(FetchDescriptor<Transaction>())
    }

    private let threadline = ParsedReceipt(merchant: "Threadline", amountCents: 5_995, date: date(2026, 12, 1, 13, 52))

    @Test("A receipt is saved for review, as a Receipt, and doesn't count until checked")
    func savesForReview() async throws {
        let outcome = try await importer(FakeReceiptReader(threadline)).importEmail(Emails.order)
        #expect(outcome == .added(merchant: "Threadline", amountCents: 5_995))
        let saved = try #require(try transactions().first)
        #expect(saved.source == .email && saved.needsReview)
        #expect(saved.date == date(2026, 12, 1, 13, 52))
        let entry = BudgetEntry(date: saved.date, myShareCents: 5_995, category: nil, source: .email, needsReview: true)
        #expect(!entry.countsTowardBudget)
    }

    @Test("Emails that don't look like receipts never reach Claude")
    func filteredOnPhone() async throws {
        let reader = FakeReceiptReader(threadline)
        for email in [Emails.chat, Emails.promo, Emails.shipped] {
            #expect(try await importer(reader).importEmail(email) == .notAReceipt)
        }
        #expect(reader.calls == 0)
        #expect(try transactions().isEmpty)
    }

    @Test("The same email twice is read once")
    func sameEmailTwice() async throws {
        let reader = FakeReceiptReader(threadline)
        _ = try await importer(reader).importEmail(Emails.order)
        let second = try await importer(reader).importEmail(Emails.order)
        #expect(second == .alreadySeen)
        let count = try transactions().count
        #expect(reader.calls == 1 && count == 1)
    }

    @Test("Order confirmed + receipt for the same order adds it once")
    func sameOrderTwoEmails() async throws {
        _ = try await importer(FakeReceiptReader(threadline)).importEmail(Emails.order)
        let later = ParsedReceipt(merchant: "THREADLINE Australia", amountCents: 5_995, date: date(2026, 12, 3, 9))
        let second = ReceiptEmail(subject: "Receipt for order #48213", body: "Total paid $59.95")
        #expect(try await importer(FakeReceiptReader(later)).importEmail(second) == .duplicate)
        #expect(try transactions().count == 1)
    }

    @Test("Offline: nothing saved, and the email can be tried again")
    func offline() async throws {
        let reader = FakeReceiptReader(threadline)
        reader.fails = true
        #expect(try await importer(reader).importEmail(Emails.order) == .unreadable)
        reader.fails = false
        #expect(try await importer(reader).importEmail(Emails.order) == .added(merchant: "Threadline", amountCents: 5_995))
    }

    @Test("Known shops get their category from the rules")
    func ruleCategory() async throws {
        let receipt = ParsedReceipt(merchant: "Uniqlo", amountCents: 3_990, date: now)
        _ = try await importer(FakeReceiptReader(receipt)).importEmail(ReceiptEmail(subject: "Order confirmation", body: "Total $39.90"))
        #expect(try transactions().first?.category == .shopping)
    }
}

struct OrderPromptTests {
    @Test("Replies: amount alone, with a shop before or after, with a $")
    func parseReply() {
        #expect(OrderPrompt.parseReply("32.74", app: "HungryPanda") == .init(amountCents: 3_274, merchant: "HungryPanda"))
        #expect(OrderPrompt.parseReply("$18", app: "Uber Eats") == .init(amountCents: 1_800, merchant: "Uber Eats"))
        #expect(OrderPrompt.parseReply("32.74 HungryPanda", app: nil) == .init(amountCents: 3_274, merchant: "HungryPanda"))
        #expect(OrderPrompt.parseReply("kfc $12.50", app: "DoorDash") == .init(amountCents: 1_250, merchant: "kfc"))
        #expect(OrderPrompt.parseReply("1,204.10 at Big Shop", app: nil) == .init(amountCents: 120_410, merchant: "Big Shop"))
        #expect(OrderPrompt.parseReply("15", app: nil) == .init(amountCents: 1_500, merchant: "Food order"))
        #expect(OrderPrompt.parseReply("nothing", app: "HungryPanda") == nil)
        #expect(OrderPrompt.parseReply("0", app: "HungryPanda") == nil)
    }

    @Test("Asks at most once every 15 minutes")
    func cooldown() {
        let now = date(2026, 12, 1, 19)
        #expect(OrderPrompt.shouldAsk(lastAsked: nil, now: now))
        #expect(!OrderPrompt.shouldAsk(lastAsked: now.addingTimeInterval(-5 * 60), now: now))
        #expect(OrderPrompt.shouldAsk(lastAsked: now.addingTimeInterval(-16 * 60), now: now))
    }

    @Test("Wording with and without an app name")
    func wording() {
        #expect(OrderPrompt.title(app: "HungryPanda") == "Ordered on HungryPanda?")
        #expect(OrderPrompt.title(app: OrderPrompt.appName("  ")) == "Ordered something?")
        #expect(OrderPrompt.body(app: nil).contains("32.74 HungryPanda"))
    }

    @Test("HungryPanda is food by default")
    func hungryPandaRule() {
        #expect(CategoryRules(userRules: [:]).match("HungryPanda") == .foodAndDrink)
    }
}

struct TextReaderTests {
    @Test("If Apple's model fails, the backup reads it; with no backup the error stands")
    func fallback() async throws {
        let broken = FakeReceiptReader(nil)
        broken.fails = true
        let backup = FakeReceiptReader(ParsedReceipt(merchant: "Threadline", amountCents: 5_995, date: .now))
        let read = try await FallbackReceiptReader(first: broken, second: backup).extractReceipt(from: Emails.order, receivedAt: .now)
        #expect(read?.merchant == "Threadline" && backup.calls == 1)
        await #expect(throws: (any Error).self) {
            try await FallbackReceiptReader(first: broken, second: nil).extractReceipt(from: Emails.order, receivedAt: .now)
        }
    }

    @Test("\"Not a receipt\" from Apple's model is final: the backup isn't asked")
    func notAReceiptIsFinal() async throws {
        let backup = FakeReceiptReader(ParsedReceipt(merchant: "X", amountCents: 1, date: .now))
        let read = try await FallbackReceiptReader(first: FakeReceiptReader(nil), second: backup).extractReceipt(from: Emails.order, receivedAt: .now)
        #expect(read == nil && backup.calls == 0)
    }

    @Test("Apple's on-device model reads a real-looking receipt", .enabled(if: TextReaders.onDeviceAvailable))
    func onDeviceReceipt() async throws {
        let received = Date.now
        let read = try #require(try await AppleReceiptReader().extractReceipt(from: Emails.order, receivedAt: received))
        #expect(read.amountCents == 5_995)
        #expect(read.merchant.lowercased().contains("threadline"))
    }

    @Test("Apple's on-device model says a chat isn't a receipt", .enabled(if: TextReaders.onDeviceAvailable))
    func onDeviceNotReceipt() async throws {
        let read = try await AppleReceiptReader().extractReceipt(
            from: ReceiptEmail(subject: "Dinner Friday?", body: "Are you free at 7? It's $20 each for the set menu."),
            receivedAt: .now
        )
        #expect(read == nil)
    }

    @Test("Apple's on-device model reads a transfer the parser couldn't", .enabled(if: TextReaders.onDeviceAvailable))
    func onDeviceTransfer() async throws {
        let text = "9:41\nPaid A$45.00 to\nRiver Pham\nReceipt no: N1234\nToday 6:12pm\nDone"
        let read = try #require(try await AppleTransferReader().extractTransfer(fromText: text, bank: .commBank, capturedAt: .now))
        #expect(read.amountCents == 4_500)
        #expect(read.payee.lowercased().contains("river"))
    }
}

@MainActor
struct ReceiptAttachmentTests {
    private let container: ModelContainer
    init() throws { container = try SharedModelContainer.inMemory() }
    private var context: ModelContext { container.mainContext }

    /// "Thanks for your order", total only in the PDF.
    private let pdfOnly = ReceiptEmail(subject: "Thanks for your order with Threadline",
                                       body: "Hi! Thanks for your order. Your tax invoice is attached.")

    private func pdf(_ lines: [String]) -> Data {
        UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { context in
            context.beginPage()
            let text = lines.joined(separator: "\n") as NSString
            text.draw(at: CGPoint(x: 48, y: 64), withAttributes: [.font: UIFont.systemFont(ofSize: 16)])
        }
    }

    @Test("An order email with no total in its text wants its attachment opened")
    func needsAttachment() {
        #expect(ReceiptEmailFilter.needsAttachment(pdfOnly))
        #expect(!ReceiptEmailFilter.looksLikeReceipt(pdfOnly))
        #expect(!ReceiptEmailFilter.needsAttachment(Emails.order)) // total already in the text
        #expect(!ReceiptEmailFilter.needsAttachment(Emails.chat))
    }

    @Test("A PDF's text is read on the phone, and then the email counts as a receipt")
    func readsPDF() async throws {
        let text = await AttachmentTextReader().text(of: [pdf(["Threadline Pty Ltd", "Tax invoice #48213", "Total paid $59.95"])])
        #expect(text.contains("$59.95"))
        var email = pdfOnly
        email.attachmentText = text
        #expect(ReceiptEmailFilter.looksLikeReceipt(email))
        #expect(ReceiptEmailFilter.content(of: email).contains("Attachment:"))
    }

    @Test("A file that isn't a PDF or picture is skipped, not a crash")
    func junkAttachment() async {
        #expect(await AttachmentTextReader().text(of: [Data("not a file".utf8)]).isEmpty)
    }

    @Test("An order email whose total can't be read asks you, once")
    func asksForAmount() async throws {
        let importer = ReceiptEmailImporter(context: context, extractor: FakeReceiptReader(nil), now: { .now })
        #expect(try await importer.importEmail(pdfOnly) == .orderWithoutAmount)
        #expect(try await importer.importEmail(pdfOnly) == .alreadySeen)
    }

    @Test("With nobody to read it (Claude off, no Apple Intelligence), an order email asks you instead")
    func noReaderAsks() async throws {
        let importer = ReceiptEmailImporter(context: context, extractor: nil, now: { .now })
        #expect(try await importer.importEmail(Emails.order) == .orderWithoutAmount)
        #expect(try await importer.importEmail(ReceiptEmail(body: "Total $5")) == .unreadable)
    }

    @Test("Replying with just an amount to an order email names it Online order")
    func replyName() {
        #expect(OrderPrompt.parseReply("59.95", app: "Online order")?.merchant == "Online order")
    }
}

struct SetupPlanTests {
    @Test("Only the picked ways get a guide, Apple Pay first")
    func guides() {
        #expect(SetupPlan.guides(for: [.online, .tap]) == [.applePay, .receipts])
        #expect(SetupPlan.guides(for: [.food, .transfers]) == [.transfers, .orders])
        #expect(SetupPlan.guides(for: []).isEmpty)
    }

    @Test("Summary counts automations")
    func summary() {
        #expect(SetupPlan.summary(for: []) == "")
        #expect(SetupPlan.summary(for: [.tap]) == "1 automation · about a minute")
        #expect(SetupPlan.summary(for: [.tap, .food, .online]) == "3 automations · about 3 minutes")
    }

    @Test("The button goes to the first guide not done yet, then nothing")
    func next() {
        let ways: Set<PaymentWay> = [.tap, .food]
        #expect(SetupPlan.nextGuide(for: ways, isDone: { _ in false }) == .applePay)
        #expect(SetupPlan.nextGuide(for: ways, isDone: { $0 == .applePay }) == .orders)
        #expect(SetupPlan.nextGuide(for: ways, isDone: { _ in true }) == nil)
    }

    @Test("Picks are saved and read back; never picked = Apple Pay only")
    func storage() {
        #expect(SetupPlan.decode(nil) == [.tap])
        #expect(SetupPlan.decode("") == [])
        #expect(SetupPlan.decode(SetupPlan.encode([.food, .online])) == [.food, .online])
        #expect(SetupPlan.encode([.online, .tap]) == "tap,online")
    }
}
