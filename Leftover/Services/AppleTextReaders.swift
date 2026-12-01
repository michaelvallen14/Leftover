import Foundation
import FoundationModels

/// Reading with Apple's on-device model (Apple Intelligence, iPhone 15 Pro and
/// newer). Free, works offline, and nothing leaves the phone.

@Generable
struct ReceiptFields {
    @Guide(description: "True only for a receipt or order confirmation for something already paid for")
    var isReceipt: Bool
    @Guide(description: "Shop or brand name as people say it, e.g. Uniqlo. Empty if not a receipt")
    var merchant: String
    @Guide(description: "Total charged in dollars including delivery, fees and tax, e.g. 59.95. Empty if not a receipt")
    var total: String
    @Guide(description: "Order date and time as YYYY-MM-DD HH:mm, or empty if not shown")
    var date: String
}

@Generable
struct TransferFields {
    @Guide(description: "True only for an outgoing transfer confirmation")
    var isTransfer: Bool
    @Guide(description: "Person or business paid, as written")
    var payee: String
    @Guide(description: "Amount paid in dollars, e.g. 27.50")
    var amount: String
    @Guide(description: "Local date and time as YYYY-MM-DD HH:mm, or empty if not shown")
    var date: String
}

struct AppleReceiptReader: ReceiptExtracting {
    /// The on-device model has a small context window (about 4,000 tokens).
    static let maxCharacters = 5_000

    func extractReceipt(from email: ReceiptEmail, receivedAt: Date) async throws -> ParsedReceipt? {
        let session = LanguageModelSession(instructions: ClaudeReceiptAPI.systemPrompt)
        let text = String(ReceiptEmailFilter.plainText(email.body).prefix(Self.maxCharacters))
        let prompt = """
        Received: \(receivedAt.formatted(.iso8601.year().month().day())).
        Subject: \(email.subject.isEmpty ? "(not given)" : email.subject)

        Email:
        \(text)
        """
        let fields = try await session.respond(to: prompt, generating: ReceiptFields.self).content
        return ReadFields.receipt(isReceipt: fields.isReceipt, merchant: fields.merchant, total: fields.total,
                                  date: fields.date, receivedAt: receivedAt, timeZone: .current)
    }
}

struct AppleTransferReader: TransferExtracting {
    func extractTransfer(fromText text: String, bank: TransferBank, capturedAt: Date) async throws -> ParsedTransfer? {
        let session = LanguageModelSession(instructions: ClaudeTransferAPI.systemPrompt)
        let prompt = """
        Bank: \(bank.rawValue). Screenshot taken: \(capturedAt.formatted(.iso8601.year().month().day())).

        Recognised text:
        \(text.prefix(AppleReceiptReader.maxCharacters))
        """
        let fields = try await session.respond(to: prompt, generating: TransferFields.self).content
        return ReadFields.transfer(isTransfer: fields.isTransfer, payee: fields.payee, amount: fields.amount,
                                   date: fields.date, bank: bank, capturedAt: capturedAt, timeZone: .current)
    }
}

/// Tries the first reader; if it fails (not if it says "not a receipt"),
/// tries the second.
struct FallbackReceiptReader: ReceiptExtracting {
    let first: ReceiptExtracting
    let second: ReceiptExtracting?

    func extractReceipt(from email: ReceiptEmail, receivedAt: Date) async throws -> ParsedReceipt? {
        do {
            return try await first.extractReceipt(from: email, receivedAt: receivedAt)
        } catch {
            guard let second else { throw error }
            return try await second.extractReceipt(from: email, receivedAt: receivedAt)
        }
    }
}

struct FallbackTransferReader: TransferExtracting {
    let first: TransferExtracting
    let second: TransferExtracting?

    func extractTransfer(fromText text: String, bank: TransferBank, capturedAt: Date) async throws -> ParsedTransfer? {
        do {
            return try await first.extractTransfer(fromText: text, bank: bank, capturedAt: capturedAt)
        } catch {
            guard let second else { throw error }
            return try await second.extractTransfer(fromText: text, bank: bank, capturedAt: capturedAt)
        }
    }
}

/// Picks who reads receipt emails and hard-to-read screenshots:
/// 1. Apple's on-device model, when this iPhone has Apple Intelligence.
/// 2. Claude, only if "Read with Claude" is on (and as a backup to 1).
/// 3. Nobody: emails are skipped, screenshots the phone can't read are skipped.
enum TextReaders {
    static var onDeviceAvailable: Bool {
        SystemLanguageModel.default.isAvailable
    }

    private static var claudeKey: String? {
        AppSettings.claudeReadingAllowed ? Secrets.claudeAPIKey : nil
    }

    static func receiptReader() -> ReceiptExtracting? {
        let claude = claudeKey.map { ClaudeReceiptClient(apiKey: $0) as ReceiptExtracting }
        guard onDeviceAvailable else { return claude }
        return FallbackReceiptReader(first: AppleReceiptReader(), second: claude)
    }

    static func transferReader() -> TransferExtracting? {
        let claude = claudeKey.map { ClaudeTransferClient(apiKey: $0) as TransferExtracting }
        guard onDeviceAvailable else { return claude }
        return FallbackTransferReader(first: AppleTransferReader(), second: claude)
    }
}
