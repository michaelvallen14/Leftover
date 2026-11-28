import Foundation

/// Shortcuts can fire the same Wallet automation twice. This guard treats a
/// tap as a repeat if one with the same merchant and amount was logged within
/// the last 60 seconds.
nonisolated enum DuplicateGuard {
    static let window: TimeInterval = 60

    /// The minimum the guard needs to know about an earlier tap.
    struct LoggedTap: Equatable, Sendable {
        let merchant: String
        let amountCents: Int
        let loggedAt: Date
    }

    static func isDuplicate(
        merchant: String,
        amountCents: Int,
        at now: Date,
        recent: [LoggedTap]
    ) -> Bool {
        let key = normalise(merchant)
        return recent.contains { tap in
            tap.amountCents == amountCents
                && normalise(tap.merchant) == key
                && abs(now.timeIntervalSince(tap.loggedAt)) <= window
        }
    }

    /// "  Coles  Carlton " and "coles carlton" are the same merchant.
    static func normalise(_ merchant: String) -> String {
        merchant
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
