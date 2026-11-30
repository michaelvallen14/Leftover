import SwiftUI
import SwiftData

/// The weekly recap: Lefty in that week's mood, the verdict and Lefty's
/// line, the week's spending line against the budget, three quick facts,
/// and a button to share it. Opened from the Sunday notification or from a
/// past week in History.
struct WeeklyRecapView: View {
    let weekStart: Date

    @Query private var transactions: [Transaction]
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dismiss) private var dismiss
    @State private var isSharing = false
    @ScaledMetric(relativeTo: .largeTitle) private var leftySize: CGFloat = 140

    init(weekStart: Date) {
        self.weekStart = weekStart
        // Half a year back is plenty for the streak and the average.
        let earliest = BudgetWeek.mondayCalendar().date(byAdding: .weekOfYear, value: -26, to: weekStart) ?? weekStart
        _transactions = Query(filter: #Predicate<Transaction> { $0.date >= earliest })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let recap {
                    content(recap)
                } else {
                    Text("Nothing logged that week.")
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .appBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .sheet(isPresented: $isSharing) {
                if let recap { ShareRecapView(recap: recap) }
            }
        }
    }

    private var recap: WeeklyRecap? {
        let entries = transactions.map { $0.budgetEntry(catalog) }
        let weeks = SpendingHistory.weeks(entries: entries, budgetCents: budgetCents, now: .now, limit: 27)
        guard let index = weeks.firstIndex(where: { $0.start == weekStart }) else { return nil }
        let week = BudgetWeek(containing: weekStart)
        var totals: [CategoryID: Int] = [:]
        for entry in entries where week.contains(entry.date) && entry.countsTowardBudget {
            if let category = entry.category { totals[category, default: 0] += entry.myShareCents }
        }
        return WeeklyRecap(weeks: weeks, index: index, categoryTotals: totals)
    }

    private func content(_ recap: WeeklyRecap) -> some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.m) {
                Text(HistoryText.eyebrow(for: recap.week))
                    .font(Theme.Fonts.sectionHeader)
                    .tracking(1.2)
                    .foregroundStyle(Theme.Colors.textSecondary)
                AvatarView(mood: recap.mood, size: leftySize, animated: true)
                    .padding(.vertical, Theme.Spacing.s)
                VStack(spacing: Theme.Spacing.s) {
                    Text(recap.headline)
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .foregroundStyle(recap.week.isOver ? Theme.Colors.coral : Theme.Colors.textPrimary)
                    Text(recap.quote)
                        .font(Theme.Fonts.body.weight(.medium))
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(spentLine(recap))
                        .font(Theme.Fonts.secondary)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Spacing.l)
                .accessibilityElement(children: .combine)

                RecapCurve(week: recap.week)
                    .frame(height: 110)
                    .padding(.vertical, Theme.Spacing.s)

                facts(recap)
                    .padding(.horizontal, Theme.Spacing.l)
            }
            .padding(.bottom, Theme.Spacing.l)
        }
        .safeAreaInset(edge: .bottom) {
            Button { isSharing = true } label: {
                Label("Share my week", systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.onMint)
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(Theme.Colors.mint)
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.bottom, Theme.Spacing.s)
        }
    }

    private func spentLine(_ recap: WeeklyRecap) -> String {
        var line = "You spent \(MoneyFormatter.wholeDollars(cents: recap.week.spentCents)) of \(MoneyFormatter.wholeDollars(cents: recap.week.budgetCents))"
        if let difference = recap.versusAverageCents, difference != 0 {
            let amount = MoneyFormatter.wholeDollars(cents: abs(difference))
            line += difference < 0 ? ", \(amount) less than your usual week." : ", \(amount) more than your usual week."
        } else {
            line += "."
        }
        return line
    }

    private func facts(_ recap: WeeklyRecap) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            fact("TOP", recap.topCategory.map { catalog.info(for: $0.id).name } ?? "Nothing yet",
                 recap.topCategory.map { MoneyFormatter.wholeDollars(cents: $0.cents) } ?? "")
            fact("BIGGEST DAY", recap.biggestDay.map { HistoryText.fullDayNames[$0.day] } ?? "None",
                 recap.biggestDay.map { MoneyFormatter.wholeDollars(cents: $0.cents) } ?? "")
            fact("STREAK", recap.streak == 1 ? "1 week" : "\(recap.streak) weeks",
                 recap.streak == 0 ? "starts next week" : "under budget")
        }
    }

    private func fact(_ title: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(value)
                .font(Theme.Fonts.rowTitle)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(detail)
                .font(Theme.Fonts.rowDetail.monospacedDigit())
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The week's running total against the budget, edge to edge. Used on the
/// recap screen and the Chart share card.
struct RecapCurve: View {
    let week: SpendingHistory.Week
    var ink: Color? = nil
    var showsLabel = true

    var body: some View {
        let color = ink ?? (week.isOver ? Theme.Colors.coral : Theme.Colors.mint)
        GeometryReader { proxy in
            let budgetY = proxy.size.height * (1 - WeekChartScale.height(week.budgetCents, week: week))
            let points = SpendCurve.Points(week: week)
            ZStack(alignment: .topTrailing) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: budgetY))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: budgetY))
                }
                .stroke(Color.white.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                SpendArea(points: points)
                    .fill(LinearGradient(colors: [color.opacity(0.32), color.opacity(0)], startPoint: .top, endPoint: .bottom))
                SpendCurve(points: points)
                    .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                if showsLabel {
                    Text("BUDGET \(MoneyFormatter.wholeDollars(cents: week.budgetCents))")
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .padding(.trailing, Theme.Spacing.m)
                        .offset(y: max(budgetY - 16, 0))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
