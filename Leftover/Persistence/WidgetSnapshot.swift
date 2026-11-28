import Foundation

/// This week's budget figures, saved by the app into the App Group for the
/// widgets to read. Shared with the widget target.
///
/// The widget works out days left, mood and the start of a new week itself,
/// so it stays right even when the app hasn't been opened for a while.
nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    static let storageKey = "widgetSnapshot"

    var weekStart: Date
    var spentCents: Int
    var budgetCents: Int

    /// What the widget shows at a given moment.
    struct Display: Equatable, Sendable {
        let remainingCents: Int
        let spentCents: Int
        let budgetCents: Int
        let daysLeft: Int
        let mood: AvatarMood

        var fractionUsed: Double {
            budgetCents > 0 ? Double(spentCents) / Double(budgetCents) : 0
        }
    }

    func display(at now: Date, calendar: Calendar = BudgetWeek.mondayCalendar()) -> Display {
        let week = BudgetWeek(containing: now, calendar: calendar)
        // A new week has started since the app last saved: nothing spent yet.
        let spent = week.contains(weekStart) ? spentCents : 0
        let fraction = budgetCents > 0 ? Double(spent) / Double(budgetCents) : 0
        return Display(
            remainingCents: budgetCents - spent,
            spentCents: spent,
            budgetCents: budgetCents,
            daysLeft: week.daysLeft(from: now),
            mood: AvatarMood(fractionUsed: fraction)
        )
    }

    // MARK: - Storage

    static func load(from defaults: UserDefaults = AppGroup.defaults) -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save(to defaults: UserDefaults = AppGroup.defaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
