import Foundation

/// The minimum the owed maths needs to know about a split share.
nonisolated struct OwedShare: Equatable, Sendable {
    let personKey: String
    let personName: String
    let amountCents: Int
    let isPaid: Bool
    var paidAt: Date? = nil
    /// What it was for, e.g. the merchant ("Padel Club").
    var label: String = ""
    var date: Date = .distantPast
}

/// One thing a person owes you for: "Padel Club $30".
nonisolated struct OwedItem: Equatable, Sendable {
    let label: String
    let amountCents: Int
}

nonisolated struct PersonOwed: Equatable, Identifiable, Sendable {
    let personKey: String
    let name: String
    let totalCents: Int
    /// What they owe for, oldest first. Adds up to `totalCents`.
    let items: [OwedItem]
    var paymentCount: Int { items.count }
    var id: String { personKey }
}

/// One "paid back" moment: everything a person repaid in one tap.
nonisolated struct PaidBack: Equatable, Identifiable, Sendable {
    let personKey: String
    let name: String
    let totalCents: Int
    let paidAt: Date
    var id: String { Self.groupKey(personKey, paidAt) }

    static func groupKey(_ personKey: String, _ paidAt: Date) -> String {
        "\(personKey)|\(paidAt.timeIntervalSinceReferenceDate)"
    }
}

/// Who owes you what: unpaid shares added up per person, largest first.
nonisolated enum OwedCalculator {
    /// How long paid-back people stay visible (with Undo) on the Owed tab.
    static let paidBackVisibleFor: TimeInterval = 7 * 86_400

    static func totals(_ shares: [OwedShare]) -> [PersonOwed] {
        Dictionary(grouping: shares.filter { !$0.isPaid && $0.amountCents > 0 }, by: \.personKey)
            .map { key, shares in
                PersonOwed(
                    personKey: key,
                    name: shares[0].personName,
                    totalCents: shares.reduce(0) { $0 + $1.amountCents },
                    items: shares
                        .sorted { $0.date < $1.date }
                        .map { OwedItem(label: $0.label, amountCents: $0.amountCents) }
                )
            }
            .sorted { ($0.totalCents, $1.name) > ($1.totalCents, $0.name) }
    }

    static func grandTotal(_ owed: [PersonOwed]) -> Int {
        owed.reduce(0) { $0 + $1.totalCents }
    }

    /// Recent paybacks, newest first, so a mis-tap can be undone.
    static func recentlyPaid(_ shares: [OwedShare], now: Date) -> [PaidBack] {
        let cutoff = now.addingTimeInterval(-paidBackVisibleFor)
        let recent: [(share: OwedShare, paidAt: Date)] = shares.compactMap { share in
            guard share.isPaid, let paidAt = share.paidAt, paidAt >= cutoff else { return nil }
            return (share, paidAt)
        }
        // One group per person per tap of "Paid".
        return Dictionary(grouping: recent) { PaidBack.groupKey($0.share.personKey, $0.paidAt) }
            .values
            .map { group in
                PaidBack(
                    personKey: group[0].share.personKey,
                    name: group[0].share.personName,
                    totalCents: group.reduce(0) { $0 + $1.share.amountCents },
                    paidAt: group[0].paidAt
                )
            }
            .sorted { ($0.paidAt, $1.name) > ($1.paidAt, $0.name) }
    }
}

extension SplitShare {
    var owedShare: OwedShare? {
        guard let person else { return nil }
        return OwedShare(personKey: person.key, personName: person.name, amountCents: amountCents, isPaid: isPaid, paidAt: paidAt,
                          label: transaction?.merchant ?? "Payment", date: transaction?.date ?? createdAt)
    }
}
