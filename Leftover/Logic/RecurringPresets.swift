import Foundation

/// A common regular payment offered as a tap-to-add chip in setup. Tapping
/// one opens the add sheet already filled in with its name, category and
/// whether its amount usually varies.
nonisolated struct RecurringPreset: Identifiable, Hashable, Sendable {
    let name: String
    let category: CategoryID
    let kind: RecurringAmountKind
    let frequency: RecurringFrequency

    var id: String { name }

    /// Subscriptions count toward the weekly budget.
    static let subscriptions: [RecurringPreset] = [
        "Netflix", "Spotify", "Disney+", "YouTube Premium", "iCloud+", "Gym", "Phone plan",
    ].map { RecurringPreset(name: $0, category: .subscriptions, kind: .exact, frequency: .monthly) }

    /// Rent & bills sit outside the weekly budget. Utilities usually change
    /// every bill and come every 3 months, so they start as estimates.
    static let bills: [RecurringPreset] = [
        RecurringPreset(name: "Rent", category: .rentAndBills, kind: .exact, frequency: .weekly),
        RecurringPreset(name: "Electricity", category: .rentAndBills, kind: .estimate, frequency: .quarterly),
        RecurringPreset(name: "Gas", category: .rentAndBills, kind: .estimate, frequency: .quarterly),
        RecurringPreset(name: "Water", category: .rentAndBills, kind: .estimate, frequency: .quarterly),
        RecurringPreset(name: "Hot water", category: .rentAndBills, kind: .estimate, frequency: .quarterly),
        RecurringPreset(name: "Internet", category: .rentAndBills, kind: .exact, frequency: .monthly),
        RecurringPreset(name: "Insurance", category: .rentAndBills, kind: .exact, frequency: .monthly),
    ]

    /// The saved payment a chip stands for, matched by name ("netflix " = "Netflix").
    static func match(_ preset: RecurringPreset, in payments: [RecurringPayment]) -> RecurringPayment? {
        let key = DuplicateGuard.normalise(preset.name)
        return payments.first { DuplicateGuard.normalise($0.name) == key }
    }

    /// The line under a saved payment's name: "Quarterly · next 14 Jan",
    /// "Estimate · quarterly", or "Add amount and date".
    static func note(for payment: RecurringPayment, calendar: Calendar = .current) -> String {
        switch payment.amountKind {
        case .unknown:
            return "Add amount and date"
        case .estimate:
            return "\(payment.frequency.displayName) · estimate · next \(payment.nextDueDate(calendar: calendar).formatted(.dateTime.day().month(.abbreviated)))"
        case .exact:
            return "\(payment.frequency.displayName) · next \(payment.nextDueDate(calendar: calendar).formatted(.dateTime.day().month(.abbreviated)))"
        }
    }

    /// "$520", "~$240", or "—" when not known yet.
    static func amountText(for payment: RecurringPayment) -> String {
        switch payment.amountKind {
        case .unknown: "—"
        case .estimate: "~" + MoneyFormatter.string(cents: payment.amountCents)
        case .exact: MoneyFormatter.string(cents: payment.amountCents)
        }
    }
}
