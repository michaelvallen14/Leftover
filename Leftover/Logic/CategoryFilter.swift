import Foundation

/// Transactions filtered to one category (Transactions › filter menu).
nonisolated enum CategoryFilter {
    /// The bits of a transaction the filter needs.
    struct Item: Equatable, Sendable {
        let category: CategoryID?
        let date: Date
        let myShareCents: Int
    }

    /// Nil filter = everything. Otherwise only transactions already in
    /// that category: an uncategorised one waiting for review doesn't match
    /// until it's given the category.
    static func matches(_ category: CategoryID?, filter: CategoryID?) -> Bool {
        guard let filter else { return true }
        return category == filter
    }

    /// What was spent in each category this budget week (my share).
    static func weekTotals(
        _ items: [Item],
        now: Date,
        calendar: Calendar = BudgetWeek.mondayCalendar()
    ) -> [CategoryID: Int] {
        let week = BudgetWeek(containing: now, calendar: calendar)
        var totals: [CategoryID: Int] = [:]
        for item in items where week.contains(item.date) {
            guard let category = item.category else { continue }
            totals[category, default: 0] += item.myShareCents
        }
        return totals
    }

    /// The categories worth listing in the menu: every one that has a
    /// transaction, in the catalog's order. All of them when nothing is
    /// categorised yet.
    static func menuCategories(_ items: [Item], catalog: CategoryCatalog) -> [CategoryInfo] {
        let used = Set(items.compactMap(\.category))
        let listed = catalog.all.filter { used.contains($0.id) }
        return listed.isEmpty ? catalog.all : listed
    }
}
