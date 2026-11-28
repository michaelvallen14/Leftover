import Foundation
import SwiftData

nonisolated enum RecurringFrequency: String, CaseIterable, Codable, Identifiable, Sendable {
    case weekly
    case monthly

    var id: String { rawValue }
    var displayName: String { self == .weekly ? "Weekly" : "Monthly" }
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

    var frequency: RecurringFrequency {
        get { RecurringFrequency(rawValue: frequencyRaw) ?? .monthly }
        set { frequencyRaw = newValue.rawValue }
    }

    var category: SpendingCategory {
        get { SpendingCategory(rawValue: categoryRaw) ?? .subscriptions }
        set { categoryRaw = newValue.rawValue }
    }

    func nextDueDate(calendar: Calendar = .current) -> Date {
        RecurringSchedule.occurrence(occurrencesAdded, start: scheduleStart, frequency: frequency, calendar: calendar)
    }

    init(
        name: String,
        amountCents: Int,
        frequency: RecurringFrequency,
        category: SpendingCategory,
        firstDueDate: Date,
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
    }
}
