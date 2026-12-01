import Foundation

/// The "Paid on Uber? Reply with the amount" notification sent when you
/// close an app you pay inside (rides, food delivery, shopping). Apps like these send no receipt and
/// don't trigger the Wallet automation, so a one-line reply is the next best
/// thing.
nonisolated enum OrderPrompt {
    /// Closing the app again within this time doesn't ask again.
    static let cooldown: TimeInterval = 15 * 60

    static func appName(_ raw: String?) -> String? {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    static func shouldAsk(lastAsked: Date?, now: Date) -> Bool {
        guard let lastAsked else { return true }
        return now.timeIntervalSince(lastAsked) >= cooldown
    }

    static func title(app: String?) -> String {
        app.map { "Paid on \($0)?" } ?? "Paid for something?"
    }

    static func body(app: String?) -> String {
        app == nil
            ? "Hold to reply with the amount and where, e.g. 32.74 Uber. Just browsing? Ignore this."
            : "Hold to reply with the amount, e.g. 32.74. Just browsing? Ignore this."
    }

    static let emailTitle = "Order email without a total"
    static let emailBody = "Leftover couldn't read the amount, it's probably in an attachment. Hold to reply with the amount and shop, e.g. 59.95 Threadline."

    struct Reply: Equatable, Sendable {
        let amountCents: Int
        let merchant: String
    }

    /// "32.74", "$32.74", "32.74 kfc" or "kfc 32.74". Any words become the
    /// merchant; with none, it's the app's name ("App payment" if unknown).
    static func parseReply(_ text: String, app: String?) -> Reply? {
        guard let range = text.range(of: #"\d[\d,]*(?:\.\d{1,2})?"#, options: .regularExpression),
              let cents = AmountParser.cents(from: String(text[range])), cents > 0
        else { return nil }
        var rest = text
        rest.removeSubrange(range)
        let words = rest
            .replacingOccurrences(of: "$", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .filter { !["at", "on", "for", "aud", "dollars"].contains($0.lowercased()) }
            .joined(separator: " ")
        return Reply(amountCents: cents, merchant: words.isEmpty ? (app ?? "App payment") : words)
    }
}
