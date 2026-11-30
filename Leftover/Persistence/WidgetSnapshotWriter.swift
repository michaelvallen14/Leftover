import Foundation
import SwiftData
import WidgetKit

/// Keeps the widgets up to date: works out this week's figures, saves them
/// to the App Group, and asks WidgetKit to redraw only when they changed.
enum WidgetSnapshotWriter {
    @MainActor
    static func refresh(context: ModelContext, now: Date = .now) {
        let weekStart = BudgetWeek(containing: now).start
        let descriptor = FetchDescriptor<Transaction>(predicate: #Predicate { $0.date >= weekStart })
        let transactions = (try? context.fetch(descriptor)) ?? []
        let catalog = CategoryCatalog((try? context.fetch(FetchDescriptor<CustomCategory>())) ?? [])
        let summary = BudgetCalculator.summary(
            entries: transactions.map { $0.budgetEntry(catalog) },
            budgetCents: AppSettings.weeklyBudgetCents,
            now: now
        )
        save(summary, now: now)
    }

    static func save(_ summary: BudgetSummary, now: Date = .now) {
        // The Sunday recap carries this week's numbers, so it's kept current too.
        RecapNotifications.schedule(summary: summary, now: now)
        let snapshot = WidgetSnapshot(
            weekStart: BudgetWeek(containing: now).start,
            spentCents: summary.spentCents,
            budgetCents: summary.budgetCents
        )
        guard snapshot != WidgetSnapshot.load() else { return }
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
