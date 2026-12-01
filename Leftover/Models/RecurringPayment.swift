import Foundation
import SwiftData

nonisolated enum RecurringFrequency: String, CaseIterable, Codable, Identifiable, Sendable {
    case weekly
    case monthly
    /// Every 3 months: most Australian water, gas and power bills.
    case quarterly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .weekly: "Weekly"
        case .monthly: "Monthly"
        case .quarterly: "Quarterly"
        }
    }
}

/// How sure the amount is.
nonisolated enum RecurringAmountKind: String, CaseIterable, Codable, Identifiable, Sendable {
    /// The same every time: rent, Netflix.
    case exact
    /// Changes every bill (power, water): a usual amount, added as an
    /// estimate that waits in To review for the real figure.
    case estimate
    /// Not known yet: kept on the list, never added as a payment until the
    /// amount and date are filled in.
    case unknown

    var id: String { rawValue }

    var choiceLabel: String {
        switch self {
        case .exact: "Same each time"
        case .estimate: "It varies"
        case .unknown: "Not sure yet"
        }
    }

    var help: String {
        switch self {
        case .exact: "Like rent or Netflix. Added for you on each due date."
        case .estimate: "Like power or water. Put a usual amount. Each bill is added as an estimate, and waits in To review for the real amount."
        case .unknown: "Don't know the amount or date yet? It stays on your list so you can fill it in later. Nothing is added until then."
        }
    }
}

/// A payment that repeats: rent, wifi, Netflix. Each due date becomes a
/// transaction automatically when the app opens.
@Model
final class RecurringPayment {
    var id: UUID
    var name: String
    var amountCents: Int
    var frequencyRaw: String
    var categoryRaw: String
    /// The first due date the schedule counts from. For monthly payments its
    /// day of the month is kept (the 31st falls on the last day of short months).
    var scheduleStart: Date
    /// How many due dates have already been added as transactions.
    var occurrencesAdded: Int
    var createdAt: Date
    var amountKindRaw: String = RecurringAmountKind.exact.rawValue

    var amountKind: RecurringAmountKind {
        get { RecurringAmountKind(rawValue: amountKindRaw) ?? .exact }
        set { amountKindRaw = newValue.rawValue }
    }

    /// Saved with only a name: amount and date still to fill in.
    var needsDetails: Bool { amountKind == .unknown }

    var frequency: RecurringFrequency {
        get { RecurringFrequency(rawValue: frequencyRaw) ?? .monthly }
        set { frequencyRaw = newValue.rawValue }
    }

    var category: CategoryID {
        get { CategoryID(rawValue: categoryRaw) }
        set { categoryRaw = newValue.rawValue }
    }

    func nextDueDate(calendar: Calendar = .current) -> Date {
        RecurringSchedule.occurrence(occurrencesAdded, start: scheduleStart, frequency: frequency, calendar: calendar)
    }

    init(
        name: String,
        amountCents: Int,
        frequency: RecurringFrequency,
        category: CategoryID,
        firstDueDate: Date,
        amountKind: RecurringAmountKind = .exact,
        createdAt: Date = .now
    ) {
        self.id = UUID()
        self.name = name
        self.amountCents = amountCents
        self.frequencyRaw = frequency.rawValue
        self.categoryRaw = category.rawValue
        self.scheduleStart = firstDueDate
        self.occurrencesAdded = 0
        self.createdAt = createdAt
        self.amountKindRaw = amountKind.rawValue
    }
}
