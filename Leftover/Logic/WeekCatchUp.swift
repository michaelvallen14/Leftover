import Foundation

/// Catching up after installing mid-week: turns transactions read from bank
/// history screenshots into this week's payments to add.
nonisolated enum WeekCatchUp {
    /// One line read from a bank's transaction list.
    struct HistoryItem: Equatable, Sendable {
        let merchant: String
        let amountCents: Int
        /// Nil when the screenshot didn't show a date for it.
        let date: Date?
        /// False for money coming in (pay, refunds, transfers received).
        let outgoing: Bool
    }

    /// A payment offered for adding.
    struct Candidate: Equatable, Identifiable, Sendable {
        let id: Int
        let merchant: String
        let amountCents: Int
        let date: Date
        /// A transaction with the same amount is already saved within a day
        /// of this one, so it's offered unticked.
        let alreadyLogged: Bool
    }

    /// What's already saved this week, for the "already logged" check.
    struct Existing: Equatable, Sendable {
        let amountCents: Int
        let date: Date
    }

    /// Outgoing payments from Monday 00:00 until now, oldest first, with
    /// repeats across overlapping screenshots removed.
    static func candidates(
        from items: [HistoryItem],
        existing: [Existing],
        now: Date,
        calendar: Calendar = BudgetWeek.mondayCalendar()
    ) -> [Candidate] {
        let week = BudgetWeek(containing: now, calendar: calendar)
        var seen = Set<String>()
        var result: [Candidate] = []

        let inWeek = items
            .filter { $0.outgoing && $0.amountCents > 0 }
            .compactMap { item -> (HistoryItem, Date)? in
                // Compared by day: a payment from today counts even if the
                // screenshot only gives the date. Never later than now.
                guard let date = item.date,
                      date >= week.start,
                      calendar.startOfDay(for: date) <= calendar.startOfDay(for: now)
                else { return nil }
                return (item, min(date, now))
            }
            .sorted { $0.1 < $1.1 }

        for (item, date) in inWeek {
            // Overlapping screenshots show the same line twice.
            let key = "\(DuplicateGuard.normalise(item.merchant))|\(item.amountCents)|\(calendar.startOfDay(for: date).timeIntervalSince1970)"
            guard seen.insert(key).inserted else { continue }

            let logged = existing.contains { saved in
                saved.amountCents == item.amountCents
                    && abs(calendar.dateComponents([.day], from: calendar.startOfDay(for: saved.date), to: calendar.startOfDay(for: date)).day ?? 99) <= 1
            }
            result.append(Candidate(id: result.count, merchant: item.merchant, amountCents: item.amountCents,
                                    date: date, alreadyLogged: logged))
        }
        return result
    }

    /// Splits screenshots into small requests: 3 per batch, each batch also
    /// repeating the last screenshot of the one before, so a date header at
    /// the bottom of one screenshot still applies to the payments continuing
    /// on the next. Lines read twice are removed by `candidates`.
    /// 8 screenshots -> 0..<3, 2..<5, 4..<7, 6..<8.
    static func batches(pageCount: Int, size: Int = 3) -> [Range<Int>] {
        guard pageCount > 0, size > 1 else { return [] }
        var result: [Range<Int>] = []
        var start = 0
        while true {
            let end = min(start + size, pageCount)
            result.append(start..<end)
            if end == pageCount { break }
            start = end - 1
        }
        return result
    }

    /// True from Tuesday on: there's an earlier part of the week to catch up.
    static func isWorthOffering(now: Date, calendar: Calendar = BudgetWeek.mondayCalendar()) -> Bool {
        calendar.startOfDay(for: now) > BudgetWeek(containing: now, calendar: calendar).start
    }
}
