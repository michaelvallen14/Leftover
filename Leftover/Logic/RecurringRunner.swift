import Foundation
import SwiftData

/// Runs when the app opens: adds a transaction for every recurring payment
/// that has come due, including ones missed while the app wasn't opened.
///
/// Never adds the same due date twice: the schedule keeps count of what was
/// added, and each transaction carries a key for its payment and date that
/// is checked before inserting.
struct RecurringRunner {
    let context: ModelContext
    var now: () -> Date = { .now }
    var calendar: Calendar = .current

    @discardableResult
    func addDuePayments() throws -> Int {
        var added = 0
        for payment in try context.fetch(FetchDescriptor<RecurringPayment>()) where !payment.needsDetails {
            let due = RecurringSchedule.dueOccurrences(
                start: payment.scheduleStart,
                frequency: payment.frequency,
                alreadyAdded: payment.occurrencesAdded,
                now: now(),
                calendar: calendar
            )
            for date in due {
                let key = RecurringSchedule.occurrenceKey(paymentID: payment.id, date: date, calendar: calendar)
                guard try !alreadyAdded(key) else { continue }
                let transaction = Transaction(
                    merchant: payment.name,
                    amountCents: payment.amountCents,
                    date: date,
                    source: .subscription,
                    needsReview: payment.amountKind == .estimate,
                    createdAt: now()
                )
                transaction.isEstimate = payment.amountKind == .estimate
                transaction.category = payment.category
                transaction.recurringKey = key
                context.insert(transaction)
                added += 1
            }
            payment.occurrencesAdded += due.count
        }
        try context.save()
        return added
    }

    /// Changing the next due date or frequency restarts the schedule from that date.
    func reschedule(_ payment: RecurringPayment, nextDueDate: Date, frequency: RecurringFrequency) {
        payment.scheduleStart = calendar.startOfDay(for: nextDueDate)
        payment.frequency = frequency
        payment.occurrencesAdded = 0
    }

    private func alreadyAdded(_ key: String) throws -> Bool {
        try context.fetchCount(FetchDescriptor<Transaction>(predicate: #Predicate { $0.recurringKey == key })) > 0
    }
}
