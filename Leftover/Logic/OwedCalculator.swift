import Foundation

/// The minimum the owed maths needs to know about a split share.
nonisolated struct OwedShare: Equatable, Sendable {
    let personKey: String
    let personName: String
    let amountCents: Int
    let isPaid: Bool
}

nonisolated struct PersonOwed: Equatable, Identifiable, Sendable {
    let personKey: String
    let name: String
    let totalCents: Int
    let paymentCount: Int
    var id: String { personKey }
}

/// Who owes you what: unpaid shares added up per person, largest first.
nonisolated enum OwedCalculator {
    static func totals(_ shares: [OwedShare]) -> [PersonOwed] {
        Dictionary(grouping: shares.filter { !$0.isPaid && $0.amountCents > 0 }, by: \.personKey)
            .map { key, shares in
                PersonOwed(
                    personKey: key,
                    name: shares[0].personName,
                    totalCents: shares.reduce(0) { $0 + $1.amountCents },
                    paymentCount: shares.count
                )
            }
            .sorted { ($0.totalCents, $1.name) > ($1.totalCents, $0.name) }
    }

    static func grandTotal(_ owed: [PersonOwed]) -> Int {
        owed.reduce(0) { $0 + $1.totalCents }
    }
}

extension SplitShare {
    var owedShare: OwedShare? {
        guard let person else { return nil }
        return OwedShare(personKey: person.key, personName: person.name, amountCents: amountCents, isPaid: isPaid)
    }
}
