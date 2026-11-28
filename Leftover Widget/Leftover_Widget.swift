import SwiftUI
import WidgetKit

// MARK: - Timeline

struct BudgetEntry: TimelineEntry {
    let date: Date
    let display: WidgetSnapshot.Display
}

/// Reads the figures the app saved to the App Group. New entries at each
/// midnight keep "days left" right, and the week resets itself on Monday.
struct BudgetProvider: TimelineProvider {
    private static let sample = WidgetSnapshot(weekStart: BudgetWeek(containing: .now).start, spentCents: 33_640, budgetCents: 85_000)

    private func currentSnapshot() -> WidgetSnapshot {
        WidgetSnapshot.load() ?? WidgetSnapshot(weekStart: .distantPast, spentCents: 0, budgetCents: 85_000)
    }

    func placeholder(in context: Context) -> BudgetEntry {
        BudgetEntry(date: .now, display: Self.sample.display(at: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (BudgetEntry) -> Void) {
        let snapshot = context.isPreview && WidgetSnapshot.load() == nil ? Self.sample : currentSnapshot()
        completion(BudgetEntry(date: .now, display: snapshot.display(at: .now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BudgetEntry>) -> Void) {
        let snapshot = currentSnapshot()
        let calendar = BudgetWeek.mondayCalendar()
        let now = Date.now
        var dates = [now]
        var midnight = calendar.startOfDay(for: now)
        for _ in 0..<7 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: midnight) else { break }
            dates.append(next)
            midnight = next
        }
        let entries = dates.map { BudgetEntry(date: $0, display: snapshot.display(at: $0, calendar: calendar)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Views

/// Tapping any Leftover widget opens the manual add screen.
let addTransactionURL = URL(string: "leftover://add")!

private extension WidgetSnapshot.Display {
    var daysLeftText: String { daysLeft == 1 ? "1 day left" : "\(daysLeft) days left" }
    var headline: String { remainingCents < 0 ? "Over this week" : "Left this week" }
    var amountText: String { MoneyFormatter.string(cents: abs(remainingCents)) }
    var shortAmountText: String { MoneyFormatter.wholeDollars(cents: abs(remainingCents)) }
}

struct BudgetWidgetView: View {
    let entry: BudgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium: medium
        case .accessoryRectangular: rectangular
        case .accessoryCircular: circular
        case .accessoryInline: inline
        default: small
        }
    }

    private var display: WidgetSnapshot.Display { entry.display }

    private var small: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            AvatarView(mood: display.mood, size: 30)
            Spacer(minLength: 0)
            Text(display.headline)
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(display.amountText)
                .font(Theme.Fonts.hero(size: 30))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .widgetAccentable()
            Text(display.daysLeftText)
                .font(.caption2)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    /// Sprout and a caption across the top, the figures along the bottom,
    /// and the budget bar across the full width.
    private var medium: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.s) {
                AvatarView(mood: display.mood, size: 34)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(display.headline)
                        .font(.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Text(display.amountText)
                        .font(Theme.Fonts.hero(size: 32))
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .widgetAccentable()
                }
                Spacer(minLength: Theme.Spacing.s)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(MoneyFormatter.string(cents: display.spentCents)) spent")
                    Text("of \(MoneyFormatter.wholeDollars(cents: display.budgetCents)) · \(display.daysLeftText)")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            ProgressCapsule(fraction: display.fractionUsed, mood: display.mood)
        }
    }

    /// One of Sprout's captions for this mood, changing once a day.
    private var caption: String {
        let captions = display.mood.captions
        let day = Calendar.current.ordinality(of: .day, in: .year, for: entry.date) ?? 0
        return captions[day % captions.count]
    }

    private var rectangular: some View {
        HStack(spacing: Theme.Spacing.s) {
            AvatarView(mood: display.mood, size: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(display.headline).font(.caption2)
                Text(display.amountText)
                    .font(.system(.title3, design: .rounded, weight: .medium).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .widgetAccentable()
                Text(display.daysLeftText).font(.caption2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var circular: some View {
        Gauge(value: min(max(1 - display.fractionUsed, 0), 1)) {
            Text("Left")
        } currentValueLabel: {
            Text(display.shortAmountText)
                .minimumScaleFactor(0.5)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }

    private var inline: some View {
        Text("\(display.shortAmountText) \(display.remainingCents < 0 ? "over" : "left") · \(display.daysLeftText)")
    }
}

/// The thin budget bar, as on Home.
private struct ProgressCapsule: View {
    let fraction: Double
    let mood: AvatarMood

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.progressTrack)
                Capsule()
                    .fill(Theme.progressColor(for: mood))
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
                    .widgetAccentable()
            }
        }
        .frame(height: Theme.Size.progressBarHeight)
    }
}

// MARK: - Widgets

/// In the normal style the widget always uses the Leftover mint background,
/// whatever wallpaper the app uses. For a see-through widget, choose the
/// Clear style on the Home Screen (Edit › Customize › Clear): iOS removes
/// this background and draws the widget as glass over your wallpaper.
struct BudgetWidget: Widget {
    let kind = "LeftoverBudget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BudgetProvider()) { entry in
            BudgetWidgetView(entry: entry)
                .widgetURL(addTransactionURL)
                .containerBackground(for: .widget) { AppBackground(inWidget: true, wallpaperOverride: .mint) }
        }
        .configurationDisplayName("Left this week")
        .description("What's left of your weekly budget, and how Sprout feels about it. Tap to add a transaction.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct BudgetLockScreenWidget: Widget {
    let kind = "LeftoverBudgetLockScreen"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BudgetProvider()) { entry in
            BudgetWidgetView(entry: entry)
                .widgetURL(addTransactionURL)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Left this week")
        .description("What's left of your weekly budget. Tap to add a transaction.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

#Preview(as: .systemSmall) {
    BudgetWidget()
} timeline: {
    BudgetEntry(date: .now, display: WidgetSnapshot(weekStart: BudgetWeek(containing: .now).start, spentCents: 33_640, budgetCents: 85_000).display(at: .now))
    BudgetEntry(date: .now, display: WidgetSnapshot(weekStart: BudgetWeek(containing: .now).start, spentCents: 91_000, budgetCents: 85_000).display(at: .now))
}
