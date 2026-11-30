import Foundation

/// The Sunday recap of one budget week: the numbers, Lefty's mood, and one
/// line from Lefty. Under budget gets a happy, funny line; over budget gets
/// a sarcastic one. The notification and the recap screen use the same line.
nonisolated struct WeeklyRecap: Equatable, Sendable {
    let week: SpendingHistory.Week
    let mood: AvatarMood
    let quote: String
    /// The biggest category and what was spent in it. Nil before anything
    /// is categorised.
    let topCategory: (id: CategoryID, cents: Int)?
    /// Monday = 0.
    let biggestDay: (day: Int, cents: Int)?
    /// Spent minus the average of the earlier weeks shown. Nil with fewer
    /// than 2 earlier weeks: one week isn't "usual".
    let versusAverageCents: Int?
    /// Weeks in a row on or under budget, ending with this one. 0 if it
    /// went over.
    let streak: Int
    /// What was spent per category that week (for the receipt card).
    let categoryTotals: [CategoryID: Int]

    static func == (a: WeeklyRecap, b: WeeklyRecap) -> Bool {
        a.week == b.week && a.mood == b.mood && a.quote == b.quote
            && a.topCategory?.id == b.topCategory?.id && a.topCategory?.cents == b.topCategory?.cents
            && a.biggestDay?.day == b.biggestDay?.day && a.biggestDay?.cents == b.biggestDay?.cents
            && a.versusAverageCents == b.versusAverageCents && a.streak == b.streak
            && a.categoryTotals == b.categoryTotals
    }

    /// `weeks` oldest first (from `SpendingHistory.weeks`); `index` is the
    /// week to recap; `categoryTotals` is what was spent per category that week.
    init(weeks: [SpendingHistory.Week], index: Int, categoryTotals: [CategoryID: Int]) {
        let week = weeks[index]
        self.week = week
        self.categoryTotals = categoryTotals.filter { $0.value > 0 }
        mood = AvatarMood(fractionUsed: week.fractionUsed)
        quote = RecapQuotes.quote(for: mood, weekStart: week.start)

        topCategory = categoryTotals
            .filter { $0.value > 0 }
            .max { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }
            .map { (id: $0.key, cents: $0.value) }

        let maxDay = week.dailyCents.enumerated().max { $0.element < $1.element }
        biggestDay = maxDay.flatMap { $0.element > 0 ? (day: $0.offset, cents: $0.element) : nil }

        let earlier = weeks[..<index]
        versusAverageCents = earlier.count < 2
            ? nil
            : week.spentCents - earlier.map(\.spentCents).reduce(0, +) / earlier.count

        var count = 0
        for past in weeks[...index].reversed() {
            guard !past.isOver else { break }
            count += 1
        }
        streak = count
    }

    /// The biggest categories, largest first; the rest added up as
    /// "Everything else" once there are more than `limit`.
    func receiptLines(limit: Int = 3, name: (CategoryID) -> String) -> [(name: String, cents: Int)] {
        let sorted = categoryTotals.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }
        var lines = sorted.prefix(limit).map { (name: name($0.key), cents: $0.value) }
        let rest = sorted.dropFirst(limit).map(\.value).reduce(0, +)
        let uncategorised = week.spentCents - categoryTotals.values.reduce(0, +)
        if rest + uncategorised > 0 { lines.append((name: "Everything else", cents: rest + uncategorised)) }
        return lines
    }

    /// A week only has a recap once it's wrapped: past weeks always, this
    /// week from Sunday 8 pm, when the recap notification goes out.
    static func isAvailable(for week: SpendingHistory.Week, now: Date,
                            calendar: Calendar = BudgetWeek.mondayCalendar()) -> Bool {
        guard week.isThisWeek else { return true }
        guard let wrap = RecapNotifications.fireDate(for: now, calendar: calendar) else { return false }
        return now >= wrap
    }

    /// "$90 under budget." / "Over by $160." / "Right on budget."
    var headline: String {
        let difference = MoneyFormatter.wholeDollars(cents: abs(week.remainingCents))
        if week.isOver { return "Over by \(difference)." }
        return week.remainingCents == 0 ? "Right on budget." : "\(difference) under budget."
    }

    /// "Spent $760 of $850. $90 under budget." for the notification.
    var summaryLine: String {
        "Spent \(MoneyFormatter.wholeDollars(cents: week.spentCents)) of \(MoneyFormatter.wholeDollars(cents: week.budgetCents)). \(headline)"
    }

    /// The notification's body: the numbers, then Lefty's line.
    var notificationBody: String {
        "\(summaryLine) \(quote)"
    }
}

/// Lefty's recap lines, by mood. Original lines; the same week always gets
/// the same one, so the notification and the recap match.
nonisolated enum RecapQuotes {
    static func lines(for mood: AvatarMood) -> [String] {
        switch mood {
        case .chill:
            [
                "Look at you, being a whole financial adult.",
                "Your wallet sent a thank-you card.",
                "Under budget and over the moon.",
                "Future you is doing a little dance.",
                "Budget: respected. Vibes: immaculate.",
                "Saving money looks good on you.",
                "Not a single impulse buy survived. Legend.",
                "Lefty is framing this week and hanging it up.",
            ]
        case .alert:
            [
                "Under budget. Lefty's proud, quietly.",
                "Solid week. Your bank account nodded approvingly.",
                "Spent some, saved some. Balance, baby.",
                "A respectable week. Treat yourself (a little).",
                "You kept it together. Gold star.",
                "Not perfect, but very much winning.",
                "Lefty approves. Mostly.",
                "Calm, collected, under budget. Iconic.",
            ]
        case .stressed:
            [
                "Made it under. Barely, but it counts.",
                "Photo finish, but you crossed the line.",
                "Close call. Lefty needs a lie down.",
                "Under budget by a whisker. We'll take it.",
                "That was tense. Well played anyway.",
                "Squeaked through. Your wallet is sweating.",
                "Technically a win. Lefty is counting it.",
                "Cutting it fine, but you landed it.",
            ]
        case .meltdown:
            [
                "Bold strategy. Let's see if it pays off.",
                "The budget was more of a suggestion, apparently.",
                "Great week for the shops. Less so for you.",
                "Somewhere, a savings account is crying.",
                "Love the confidence. Hate the maths.",
                "Ah yes, the classic 'it's only a few dollars' week.",
                "Lefty isn't mad. Lefty's just disappointed.",
                "Next week, maybe the budget gets a say?",
            ]
        case .drained:
            [
                "Wow. You really committed to the bit.",
                "The budget didn't stand a chance, did it?",
                "Congrats on funding the entire economy.",
                "Lefty has left the chat. Lefty has left everything.",
                "Spectacular. Truly. Never do it again.",
                "Your wallet called. It wants a lawyer.",
                "That wasn't a budget, that was a starting point.",
                "Fresh week tomorrow. Please. For Lefty.",
            ]
        }
    }

    /// The same week and mood always give the same line.
    static func quote(for mood: AvatarMood, weekStart: Date) -> String {
        let all = lines(for: mood)
        let weekNumber = Int((weekStart.timeIntervalSinceReferenceDate / (7 * 86_400)).rounded(.down))
        return all[((weekNumber % all.count) + all.count) % all.count]
    }
}
