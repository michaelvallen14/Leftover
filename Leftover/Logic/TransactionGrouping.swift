import Foundation

/// Splits transactions into the "To review" list and day sections, newest first.
struct TransactionGrouping {
    struct DaySection: Identifiable {
        let day: Date
        let transactions: [Transaction]
        var id: Date { day }

        /// What was paid that day, as shown on the rows (full amounts).
        var totalCents: Int { transactions.reduce(0) { $0 + $1.amountCents } }
    }

    let toReview: [Transaction]
    let days: [DaySection]

    init(_ transactions: [Transaction], calendar: Calendar = .current) {
        let sorted = transactions.sorted { $0.date > $1.date }
        toReview = sorted.filter(\.needsReview)

        let reviewed = sorted.filter { !$0.needsReview }
        let byDay = Dictionary(grouping: reviewed) { calendar.startOfDay(for: $0.date) }
        days = byDay
            .map { DaySection(day: $0.key, transactions: $0.value) }
            .sorted { $0.day > $1.day }
    }

    var isEmpty: Bool { toReview.isEmpty && days.isEmpty }
}
