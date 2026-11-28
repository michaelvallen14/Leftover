import SwiftUI
import SwiftData

/// Home, with Sprout centre stage. Top to bottom: Sprout's caption in a
/// speech bubble, Sprout, the hero "left this week" number, the daily
/// allowance and days left, one thin progress bar, then one glass card with
/// the top 3 categories and "Owed to you" when someone owes you.
struct HomeView: View {
    let onSeeAllOwed: () -> Void

    @Query private var transactions: [Transaction]
    @Query(filter: #Predicate<SplitShare> { !$0.isPaid }, animation: Theme.Motion.standard) private var unpaidShares: [SplitShare]
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @AppStorage(AppSettings.Key.lastCaption) private var lastCaption = ""

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.categoryCatalog) private var catalog
    @State private var now = Date.now
    @State private var caption = ""
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize = Theme.Fonts.heroSize
    @ScaledMetric(relativeTo: .largeTitle) private var sproutSize: CGFloat = 170

    init(onSeeAllOwed: @escaping () -> Void = {}) {
        self.onSeeAllOwed = onSeeAllOwed
        // Only this week's transactions are needed.
        let weekStart = BudgetWeek(containing: .now).start
        _transactions = Query(filter: #Predicate<Transaction> { $0.date >= weekStart }, animation: Theme.Motion.standard)
    }

    var body: some View {
        let summary = BudgetCalculator.summary(
            entries: transactions.map { $0.budgetEntry(catalog) },
            budgetCents: budgetCents,
            now: now
        )
        let mood = AvatarMood(fractionUsed: summary.fractionUsed)
        let owed = OwedCalculator.totals(unpaidShares.compactMap(\.owedShare))

        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.l) {
                    sprout(mood)
                    hero(summary)
                    BudgetProgressBar(fraction: summary.fractionUsed, mood: mood)
                        .frame(maxWidth: 220)
                    summaryCard(summary, owed: owed)
                        .padding(.top, Theme.Spacing.s)
                }
                .frame(maxWidth: .infinity)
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

    /// Sprout's caption in a glass speech bubble, with Sprout under it.
    private func sprout(_ mood: AvatarMood) -> some View {
        VStack(spacing: 0) {
            Text(caption)
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.vertical, Theme.Spacing.s + 2)
                .background(CardFill(cornerRadius: Theme.Radius.capsule))
                .frame(maxWidth: 280)
                .id(caption)
                .transition(.opacity)
            AvatarView(mood: mood, size: sproutSize, animated: true)
                .id(mood)
                .transition(.opacity)
        }
        .animation(Theme.Motion.standard, value: mood)
        .animation(Theme.Motion.standard, value: caption)
        .accessibilityElement(children: .combine)
    }

    private func hero(_ summary: BudgetSummary) -> some View {
        let isOver = summary.remainingCents < 0
        let days = summary.daysLeft == 1 ? "Last day" : "\(summary.daysLeft) days left"
        return VStack(spacing: Theme.Spacing.s) {
            Text(isOver ? "Over this week" : "Left this week")
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(MoneyFormatter.string(cents: abs(summary.remainingCents)))
                .font(Theme.Fonts.hero(size: heroSize))
                .foregroundStyle(isOver ? Theme.Colors.coral : Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(countsDown: summary.remainingCents < 0))
            HStack(spacing: Theme.Spacing.s) {
                // On the last day the allowance would just repeat the big number.
                if !isOver && summary.daysLeft > 1 {
                    heroChip("\(MoneyFormatter.wholeDollars(cents: summary.dailyAllowanceCents)) / day")
                        .accessibilityLabel("\(MoneyFormatter.string(cents: summary.dailyAllowanceCents)) a day")
                }
                heroChip(days)
            }
        }
        .animation(Theme.Motion.standard, value: summary.spentCents)
        .accessibilityElement(children: .combine)
    }

    private func heroChip(_ text: String) -> some View {
        Text(text)
            .font(Theme.Fonts.secondary.monospacedDigit())
            .foregroundStyle(Theme.Colors.textPrimary)
            .contentTransition(.numericText())
            .padding(.horizontal, Theme.Spacing.m - 4)
            .padding(.vertical, Theme.Spacing.s - 1)
            .background(CardFill(cornerRadius: Theme.Radius.capsule))
    }

    /// One glass card: top categories, then who owes you.
    private func summaryCard(_ summary: BudgetSummary, owed: [PersonOwed]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            TopCategoriesCard(totals: summary.topCategories, spentCents: summary.spentCents)
            if !owed.isEmpty {
                Divider()
                    .overlay(Theme.Colors.hairline)
                    .transition(.opacity)
                OwedSummaryCard(owed: owed, onSeeAll: onSeeAllOwed)
                    .transition(.opacity)
            }
        }
        .padding(Theme.Spacing.m + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { CardFill(cornerRadius: Theme.Radius.card + 4) }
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
