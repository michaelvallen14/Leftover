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

        // Who was already paid back, and when, so editing doesn't undo it.
        var previouslyPaid: [String: Date] = [:]
        for share in transaction.splits where share.isPaid {
            if let key = share.person?.key { previouslyPaid["\(key)|\(share.amountCents)"] = share.paidAt ?? now() }
        }
        for old in transaction.splits { context.delete(old) }
        try context.save()

        for input in cleaned {
            let person = try person(named: input.name)
            let share = SplitShare(amountCents: input.amountCents, createdAt: now())
            context.insert(share)
            share.person = person
            share.transaction = transaction
            if let paidAt = previouslyPaid["\(person.key)|\(input.amountCents)"] {
                share.isPaid = true
                share.paidAt = paidAt
            }
        }
        try context.save()
    }

    /// Marks everything this person owes you as paid back, all with one
    /// timestamp so the whole payback can be undone together.
    @discardableResult
    func markPaidBack(personKey: String) throws -> Date {
        let stamp = now()
        let shares = try context.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { !$0.isPaid }))
        for share in shares where share.person?.key == personKey {
            share.isPaid = true
            share.paidAt = stamp
        }
        try context.save()
        return stamp
    }

    /// Undoes one payback (e.g. a mis-tap): those shares are owed again.
    func undoPaidBack(personKey: String, paidAt: Date) throws {
        let shares = try context.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.isPaid }))
        for share in shares where share.person?.key == personKey && share.paidAt == paidAt {
            share.isPaid = false
            share.paidAt = nil
        }
        try context.save()
    }

    enum ForgetError: Error, Equatable {
        case stillInASplit
    }

    /// Removes a saved name (e.g. a typo) so it stops being suggested.
    /// Refused while they're part of any split, so no owed money is lost.
    func forget(_ person: Person) throws {
        guard person.shares.isEmpty else { throw ForgetError.stillInASplit }
        context.delete(person)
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
