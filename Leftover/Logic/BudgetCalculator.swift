import Foundation

/// The minimum the budget maths needs to know about a transaction.
nonisolated struct BudgetEntry: Equatable, Sendable {
    let date: Date
    /// What this payment costs *me*. For group payments (M4) this is my share.
    let myShareCents: Int
    let category: CategoryID?
    let source: TransactionSource
    let needsReview: Bool
    /// Whether the category counts: false for Rent & Bills and for custom
    /// categories set to stay out of the budget.
    let categoryCountsTowardBudget: Bool

    init(date: Date, myShareCents: Int, category: CategoryID?, source: TransactionSource,
         needsReview: Bool, categoryCountsTowardBudget: Bool? = nil) {
        self.date = date
        self.myShareCents = myShareCents
        self.category = category
        self.source = source
        self.needsReview = needsReview
        self.categoryCountsTowardBudget = categoryCountsTowardBudget
            ?? category?.builtIn?.countsTowardWeeklyBudget ?? true
    }

    /// Rent & Bills sit outside the weekly budget. Transfers read from
    /// screenshots and receipts read from emails only count once checked,
    /// since the amount may be misread.
    var countsTowardBudget: Bool {
        if !categoryCountsTowardBudget { return false }
        if source.countsOnlyOnceChecked && needsReview { return false }
        return true
    }
}

/// Everything the Home screen shows about this week.
nonisolated struct BudgetSummary: Equatable, Sendable {
    struct CategoryTotal: Equatable, Sendable {
        /// `nil` = not categorised yet.
        let category: CategoryID?
        let cents: Int
    }

    let budgetCents: Int
    let spentCents: Int
    let daysLeft: Int
    let topCategories: [CategoryTotal]

    /// Negative when over budget.
    var remainingCents: Int { budgetCents - spentCents }

    /// What can be spent each remaining day (today included) to finish the
    /// week on budget, rounded down to whole cents. 0 once over budget.
    var dailyAllowanceCents: Int {
        guard remainingCents > 0, daysLeft > 0 else { return 0 }
        return remainingCents / daysLeft
    }

    /// 0 = nothing spent, 1 = exactly on budget, above 1 = over.
    var fractionUsed: Double {
        guard budgetCents > 0 else { return spentCents > 0 ? .infinity : 0 }
        return Double(spentCents) / Double(budgetCents)
    }
}

nonisolated enum BudgetCalculator {
    static func summary(
        entries: [BudgetEntry],
        budgetCents: Int,
        now: Date,
        calendar: Calendar = BudgetWeek.mondayCalendar()
    ) -> BudgetSummary {
        let week = BudgetWeek(containing: now, calendar: calendar)
        let counted = entries.filter { week.contains($0.date) && $0.countsTowardBudget }

        let totals = Dictionary(grouping: counted, by: \.category)
            .map { BudgetSummary.CategoryTotal(category: $0.key, cents: $0.value.reduce(0) { $0 + $1.myShareCents }) }
            .filter { $0.cents > 0 }
            .sorted { ($0.cents, $0.category?.rawValue ?? "") > ($1.cents, $1.category?.rawValue ?? "") }

        return BudgetSummary(
            budgetCents: budgetCents,
            spentCents: counted.reduce(0) { $0 + $1.myShareCents },
            daysLeft: week.daysLeft(from: now),
            topCategories: Array(totals.prefix(3))
        )
    }
}
