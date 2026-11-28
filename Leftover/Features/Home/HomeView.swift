import SwiftUI
import SwiftData

/// Home, top to bottom: avatar and caption, the hero "left this week" number,
/// one thin progress bar, the top 3 categories, and "Owed to you" when
/// someone owes you. Nothing else.
struct HomeView: View {
    let onSeeAllOwed: () -> Void

    @Query private var transactions: [Transaction]
    @Query(filter: #Predicate<SplitShare> { !$0.isPaid }, animation: Theme.Motion.standard) private var unpaidShares: [SplitShare]
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @AppStorage(AppSettings.Key.lastCaption) private var lastCaption = ""

    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date.now
    @State private var caption = ""
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize = Theme.Fonts.heroSize

    init(onSeeAllOwed: @escaping () -> Void = {}) {
        self.onSeeAllOwed = onSeeAllOwed
        // Only this week's transactions are needed.
        let weekStart = BudgetWeek(containing: .now).start
        _transactions = Query(filter: #Predicate<Transaction> { $0.date >= weekStart }, animation: Theme.Motion.standard)
    }

    var body: some View {
        let summary = BudgetCalculator.summary(
            entries: transactions.map(\.budgetEntry),
            budgetCents: budgetCents,
            now: now
        )
        let mood = AvatarMood(fractionUsed: summary.fractionUsed)
        let owed = OwedCalculator.totals(unpaidShares.compactMap(\.owedShare))

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    avatarRow(mood)
                    hero(summary)
                    BudgetProgressBar(fraction: summary.fractionUsed, mood: mood)
                    TopCategoriesCard(totals: summary.topCategories)
                    if !owed.isEmpty {
                        OwedSummaryCard(owed: owed, onSeeAll: onSeeAllOwed)
                            .transition(.opacity)
                    }
                }
                .animation(Theme.Motion.standard, value: owed.isEmpty)
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.m)
            }
            .scrollBounceBehavior(.basedOnSize)
            .appBackground(.home, glides: true)
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear { rotateCaption(for: mood) }
        .onChange(of: summary) { WidgetSnapshotWriter.save(summary) }
        .onChange(of: mood) { rotateCaption(for: mood) }
        .onChange(of: scenePhase) {
            if scenePhase == .active { now = .now; rotateCaption(for: mood) }
        }
    }

    private func avatarRow(_ mood: AvatarMood) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            AvatarView(mood: mood, animated: true)
                .id(mood)
                .transition(.opacity)
            Text(caption)
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(2)
                .id(caption)
                .transition(.opacity)
        }
        .animation(Theme.Motion.standard, value: mood)
        .animation(Theme.Motion.standard, value: caption)
        .accessibilityElement(children: .combine)
    }

    private func hero(_ summary: BudgetSummary) -> some View {
        let isOver = summary.remainingCents < 0
        let days = summary.daysLeft == 1 ? "1 day left" : "\(summary.daysLeft) days left"
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(isOver ? "Over this week" : "Left this week")
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(MoneyFormatter.string(cents: abs(summary.remainingCents)))
                .font(Theme.Fonts.hero(size: heroSize))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(countsDown: summary.remainingCents < 0))
            Text("\(MoneyFormatter.string(cents: summary.spentCents)) spent · \(days)")
                .font(Theme.Fonts.secondary.monospacedDigit())
                .foregroundStyle(Theme.Colors.textSecondary)
                .contentTransition(.numericText())
        }
        .animation(Theme.Motion.standard, value: summary.spentCents)
        .accessibilityElement(children: .combine)
    }

    /// A new caption each time Home appears, never the same one twice in a row.
    private func rotateCaption(for mood: AvatarMood) {
        let parts = lastCaption.split(separator: ":")
        let lastIndex = parts.first.map(String.init) == mood.rawValue ? parts.last.flatMap { Int($0) } : nil
        let index = CaptionPicker.nextIndex(count: mood.captions.count, avoiding: lastIndex)
        lastCaption = "\(mood.rawValue):\(index)"
        caption = mood.captions[index]
    }
}

#Preview {
    HomeView()
        .modelContainer(try! SharedModelContainer.inMemory())
}
