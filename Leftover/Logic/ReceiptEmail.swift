import CryptoKit
import Foundation

/// One email handed over by the Shortcuts Email automation.
nonisolated struct ReceiptEmail: Equatable, Sendable {
    var subject: String = ""
    var body: String
    /// Text read on the phone from attached PDFs or images, if any.
    var attachmentText: String = ""

    /// Identifies the email by its content, so it's only read once even if
    /// the automation runs twice.
    var contentHash: String {
        let digest = SHA256.hash(data: Data("email\n\(subject)\n\(body)".utf8))
        return "email:" + digest.map { String(format: "%02x", $0) }.joined()
    }
}

/// What Claude read from a receipt email.
nonisolated struct ParsedReceipt: Equatable, Sendable {
    let merchant: String
    let amountCents: Int
    let date: Date
}

/// The free, on-phone check that runs on every email. Only emails that look
/// like a receipt (receipt words AND a dollar amount, and not a shipping
/// update or a promo) are sent on to Claude.
nonisolated enum ReceiptEmailFilter {
    /// Any of these, in the subject or body.
    static let receiptWords = [
        "receipt", "invoice", "order", "purchase", "payment", "paid", "total",
        "thanks for shopping", "thank you for shopping", "booking", "charged",
    ]

    /// A subject with any of these is about an order already logged, or an ad.
    static let skipSubjectWords = [
        "shipped", "dispatched", "on its way", "on the way", "out for delivery",
        "delivered", "ready for pickup", "ready for collection", "tracking",
        "refund", "return", "cancelled", "canceled", "review", "survey",
        "rate your", "how did we do", "% off", "sale", "deal", "newsletter",
        "abandoned", "still thinking", "left in your cart", "left in your bag",
        "statement", "password", "verify", "sign in", "security",
    ]

    /// Phrases only a real order or receipt email uses. When one of these has
    /// no readable total (it's in an attachment Leftover couldn't get),
    /// Leftover asks you for the amount instead of skipping it.
    static let orderPhrases = [
        "thanks for your order", "thank you for your order", "order confirmed",
        "order confirmation", "order is confirmed", "we've received your order",
        "we have received your order", "thanks for shopping", "thank you for shopping",
        "thanks for your purchase", "thank you for your purchase", "your receipt",
        "tax invoice", "payment received",
    ]

    static func looksLikeReceipt(_ email: ReceiptEmail) -> Bool {
        guard !isSkippedSubject(email) else { return false }
        let text = searchText(email)
        guard receiptWords.contains(where: text.contains) else { return false }
        return hasAmount(text)
    }

    /// A real order email, total or not.
    static func isOrderMessage(_ email: ReceiptEmail) -> Bool {
        !isSkippedSubject(email) && orderPhrases.contains(where: searchText(email).contains)
    }

    /// Worth opening the attachments: an order email whose text has no total.
    static func needsAttachment(_ email: ReceiptEmail) -> Bool {
        email.attachmentText.isEmpty && !hasAmount(searchText(email))
            && (isOrderMessage(email) || receiptWords.contains(where: searchText(email).contains))
    }

    /// Everything a reader is given: the email's words, then the attachment's.
    static func content(of email: ReceiptEmail) -> String {
        let body = plainText(email.body)
        let attachment = plainText(email.attachmentText)
        let joined = attachment.isEmpty ? body : body + "\n\nAttachment:\n" + attachment
        return String(joined.prefix(maxCharacters))
    }

    private static func isSkippedSubject(_ email: ReceiptEmail) -> Bool {
        let subject = email.subject.lowercased()
        return skipSubjectWords.contains(where: subject.contains)
    }

    private static func searchText(_ email: ReceiptEmail) -> String {
        (email.subject + "\n" + content(of: email)).lowercased()
    }

    private static func hasAmount(_ text: String) -> Bool {
        text.range(of: #"(\$|a\$|aud|usd)\s?\d"#, options: .regularExpression) != nil
    }

    /// Most of a receipt that matters is near the top, and this keeps each
    /// Claude request small.
    static let maxCharacters = 8_000

    /// Email bodies can be HTML. Keeps the words, drops tags, styles and
    /// extra blank space, and trims to `maxCharacters`.
    static func plainText(_ body: String) -> String {
        var text = body
        if text.range(of: "<[a-zA-Z/!]", options: .regularExpression) != nil {
            text = text.replacingOccurrences(of: #"(?is)<(style|script|head)[^>]*>.*?</\1>"#, with: " ", options: .regularExpression)
            text = text.replacingOccurrences(of: #"(?i)<br\s*/?>|</(p|div|tr|li|h\d)>"#, with: "\n", options: .regularExpression)
            text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            for (entity, character) in ["&nbsp;": " ", "&amp;": "&", "&#36;": "$", "&dollar;": "$", "&quot;": "\"", "&#39;": "'", "&lt;": "<", "&gt;": ">"] {
                text = text.replacingOccurrences(of: entity, with: character)
            }
        }
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.split(whereSeparator: { $0 == " " || $0 == "\t" }).joined(separator: " ") }
            .filter { !$0.isEmpty }
        return String(lines.joined(separator: "\n").prefix(maxCharacters))
    }
}
