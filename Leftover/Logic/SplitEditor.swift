import Foundation
import SwiftData

/// Saves group splits and records people paying you back.
struct SplitEditor {
    struct ShareInput: Equatable {
        let name: String
        let amountCents: Int
    }

    enum SplitError: Error, Equatable {
        case invalidShares
    }

    let context: ModelContext
    var now: () -> Date = { .now }

    /// Replaces the transaction's split. An empty list means "not a group payment".
    /// People who were already marked paid stay paid if their amount is unchanged.
    func saveSplit(for transaction: Transaction, shares: [ShareInput]) throws {
        let cleaned = shares
            .map { ShareInput(name: $0.name.trimmingCharacters(in: .whitespacesAndNewlines), amountCents: $0.amountCents) }
            .filter { !$0.name.isEmpty }
        if !cleaned.isEmpty {
            guard SplitCalculator.isValid(totalCents: transaction.amountCents, otherShares: cleaned.map(\.amountCents))
            else { throw SplitError.invalidShares }
        }

        let previouslyPaid = Set(transaction.splits.compactMap { share -> String? in
            guard share.isPaid, let key = share.person?.key else { return nil }
            return "\(key)|\(share.amountCents)"
        })
        for old in transaction.splits { context.delete(old) }
        try context.save()

        for input in cleaned {
            let person = try person(named: input.name)
            let share = SplitShare(amountCents: input.amountCents, createdAt: now())
            context.insert(share)
            share.person = person
            share.transaction = transaction
            if previouslyPaid.contains("\(person.key)|\(input.amountCents)") {
                share.isPaid = true
                share.paidAt = now()
            }
        }
        try context.save()
    }

    /// Marks everything this person owes you as paid back.
    func markPaidBack(personKey: String) throws {
        let shares = try context.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { !$0.isPaid }))
        for share in shares where share.person?.key == personKey {
            share.isPaid = true
            share.paidAt = now()
        }
        try context.save()
    }

    /// Finds someone by name (ignoring case and spacing) or adds them.
    private func person(named name: String) throws -> Person {
        let key = Person.key(for: name)
        let existing = try context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.key == key })).first
        let person = existing ?? Person(name: name, lastUsedAt: now())
        if existing == nil { context.insert(person) }
        person.lastUsedAt = now()
        return person
    }
}
