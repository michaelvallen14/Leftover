import SwiftUI
import SwiftData

/// History: one budget week at a time, full screen, no cards.
///
/// Top to bottom: the week's dates, what was spent (big), a one-line
/// verdict and Lefty in that week's mood; then an edge-to-edge chart of
/// spending adding up from Monday to Sunday against the budget and an even
/// pace; drag across it (or tap a day) to read any day; and a strip of the
/// last 10 weeks as slim bars to pick a week.
struct HistoryView: View {
    var body: some View {
        NavigationStack {
            HistoryContent()
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// The History screen itself, without its navigation stack.
struct HistoryContent: View {
    @Query private var transactions: [Transaction]
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents

    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.scenePhase) private var scenePhase
    @State private var now = Date.now
    /// Nil = this week.
    @State private var selectedWeek: Date?
    /// Nil = the latest day that has happened.
    @State private var selectedDay: Int?

    init() {
        // Ten weeks back from the start of this week is all History shows.
        let calendar = BudgetWeek.mondayCalendar()
        let thisWeek = BudgetWeek(containing: .now, calendar: calendar).start
        let earliest = calendar.date(byAdding: .weekOfYear, value: -9, to: thisWeek) ?? thisWeek
        _transactions = Query(filter: #Predicate<Transaction> { $0.date >= earliest })
    }

    var body: some View {
        let weeks = SpendingHistory.weeks(
            entries: transactions.map { $0.budgetEntry(catalog) },
            budgetCents: budgetCents,
            now: now
        )
        let week = weeks.first { $0.start == selectedWeek } ?? weeks[weeks.count - 1]
        let day = min(selectedDay ?? SpendingHistory.defaultDay(for: week), week.daysElapsed - 1)

        VStack(spacing: 0) {
                HistoryHeader(week: week, now: now)
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.top, Theme.Spacing.m)
                WeekReplayChart(week: week, day: day) { selectedDay = $0 }
                    .padding(.top, Theme.Spacing.m)
                WeekStrip(weeks: weeks, selected: week.start) { start in
                    selectedWeek = start
                    selectedDay = nil
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.m)
                .padding(.bottom, Theme.Spacing.s)
            }
        .animation(Theme.Motion.standard, value: week)
        .appBackground(.history, glides: true)
        .sensoryFeedback(.selection, trigger: day)
        .sensoryFeedback(.selection, trigger: week.start)
        .onChange(of: scenePhase) {
            if scenePhase == .active { now = .now }
        }
    }
}

// MARK: - Header

private struct HistoryHeader: View {
    let week: SpendingHistory.Week
    let now: Date

    @ScaledMetric(relativeTo: .largeTitle) private var totalSize: CGFloat = 56
    @ScaledMetric(relativeTo: .largeTitle) private var leftySize: CGFloat = 58

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(HistoryText.eyebrow(for: week))
                    .font(Theme.Fonts.sectionHeader)
                    .tracking(1.2)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Text(MoneyFormatter.wholeDollars(cents: week.spentCents))
                    .font(Theme.Fonts.hero(size: totalSize))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(HistoryText.verdict(for: week, now: now))
                    .font(Theme.Fonts.body.weight(.medium))
                    .foregroundStyle(week.isOver ? Theme.Colors.coral : Theme.Colors.mint)
                    .contentTransition(.opacity)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            // Tap Lefty for that week's recap, once the week is wrapped.
            if WeeklyRecap.isAvailable(for: week, now: now) {
                recapButton
            } else {
                AvatarView(mood: AvatarMood(fractionUsed: week.fractionUsed), size: leftySize, animated: true)
                    .id(AvatarMood(fractionUsed: week.fractionUsed))
                    .transition(.opacity)
                    .padding(.top, Theme.Spacing.s)
                    .accessibilityHidden(true)
            }
        }
    }

    private var recapButton: some View {
        Button { AppRouter.shared.openRecap(weekStart: week.start) } label: {
            VStack(spacing: Theme.Spacing.xs) {
                AvatarView(mood: AvatarMood(fractionUsed: week.fractionUsed), size: leftySize, animated: true)
                    .id(AvatarMood(fractionUsed: week.fractionUsed))
                    .transition(.opacity)
                Text("Recap")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.Colors.mint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, Theme.Spacing.s)
        .accessibilityLabel("Open this week's recap")
    }
}

/// The words on the History tab, kept out of the views so they can be tested.
nonisolated enum HistoryText {
    static func eyebrow(for week: SpendingHistory.Week, calendar: Calendar = BudgetWeek.mondayCalendar()) -> String {
        let sunday = calendar.date(byAdding: .day, value: 6, to: week.start) ?? week.start
        let range = "\(dayMonth(week.start, calendar: calendar)) – \(dayMonth(sunday, calendar: calendar))".uppercased()
        return week.isThisWeek ? "THIS WEEK · \(range)" : range
    }

    static func verdict(for week: SpendingHistory.Week, now: Date) -> String {
        let difference = MoneyFormatter.wholeDollars(cents: abs(week.remainingCents))
        if week.isOver { return "Over budget by \(difference)" }
        if week.isThisWeek {
            let daysLeft = 7 - week.daysElapsed + 1
            return daysLeft == 1 ? "\(difference) left, last day" : "\(difference) left, \(daysLeft) days to go"
        }
        return week.remainingCents == 0 ? "Right on budget" : "\(difference) under budget"
    }

    static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static let fullDayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    static func dayMonth(_ date: Date, calendar: Calendar = BudgetWeek.mondayCalendar()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_AU")
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }
}

// MARK: - Chart

/// Where things sit on the chart, as fractions of its size: 0 is the
/// bottom, 1 the top. The top leaves room above the budget line and above
/// a week that went over.
nonisolated enum WeekChartScale {
    static func topCents(for week: SpendingHistory.Week) -> Int {
        max(Int(Double(week.budgetCents) * 1.15), Int(Double(week.spentCents) * 1.1), 1)
    }

    static func height(_ cents: Int, week: SpendingHistory.Week) -> Double {
        Double(cents) / Double(topCents(for: week))
    }

    /// The middle of each day's column, 0 to 1 across.
    static func x(day: Int) -> Double {
        (Double(day) + 0.5) / 7
    }

    /// The day under a finger at `fraction` across the chart, never past
    /// the last day that has happened.
    static func day(at fraction: Double, daysElapsed: Int) -> Int {
        min(max(Int(fraction * 7), 0), max(daysElapsed - 1, 0))
    }
}

private struct WeekReplayChart: View {
    let week: SpendingHistory.Week
    let day: Int
    let onSelect: (Int) -> Void

    /// Room under the chart for the day names.
    private let dayRowHeight: CGFloat = 32

    var body: some View {
        let cumulative = week.cumulativeCents
        let ink = week.isOver ? Theme.Colors.coral : Theme.Colors.mint

        GeometryReader { proxy in
            let plot = CGSize(width: proxy.size.width, height: max(proxy.size.height - dayRowHeight, 1))
            let y = { (cents: Int) in plot.height * (1 - WeekChartScale.height(cents, week: week)) }
            let dotX = plot.width * WeekChartScale.x(day: day)
            let dotY = y(cumulative[day])
            let budgetY = y(week.budgetCents)

            ZStack(alignment: .topLeading) {
                // Budget line across the whole screen, labelled on the right.
                Path { path in
                    path.move(to: CGPoint(x: 0, y: budgetY))
                    path.addLine(to: CGPoint(x: plot.width, y: budgetY))
                }
                .stroke(Theme.Colors.textSecondary.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                Text("BUDGET \(MoneyFormatter.wholeDollars(cents: week.budgetCents))")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .position(x: plot.width - 60, y: budgetY - 12)

                // An even pace from nothing on Monday to the budget on Sunday.
                Path { path in
                    path.move(to: CGPoint(x: 0, y: plot.height))
                    path.addLine(to: CGPoint(x: plot.width, y: budgetY))
                }
                .stroke(Theme.Colors.textSecondary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [2, 5]))

                let curve = SpendCurve(points: SpendCurve.Points(week: week))
                curve.area()
                    .fill(LinearGradient(colors: [ink.opacity(0.3), ink.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .frame(width: plot.width, height: plot.height)
                curve
                    .stroke(ink, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: plot.width, height: plot.height)

                // The selected day: a guide, a dot and its numbers.
                Rectangle()
                    .fill(LinearGradient(colors: [.clear, Theme.Colors.textPrimary.opacity(0.5), Theme.Colors.textPrimary.opacity(0.5), .clear],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 1, height: plot.height)
                    .position(x: dotX, y: plot.height / 2)
                Circle()
                    .fill(Theme.Colors.textPrimary)
                    .frame(width: 12, height: 12)
                    .background(Circle().fill(ink.opacity(0.3)).frame(width: 24, height: 24))
                    .position(x: dotX, y: dotY)
                readout(cumulative: cumulative)
                    .fixedSize()
                    .position(
                        x: min(max(dotX, 64), plot.width - 64),
                        y: dotY - 60 > 30 ? dotY - 52 : dotY + 52
                    )

                // Day names, tappable.
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { index in
                        Button { if index < week.daysElapsed { onSelect(index) } } label: {
                            Text(HistoryText.dayNames[index])
                                .font(.caption.weight(index == day ? .bold : .medium))
                                .foregroundStyle(index == day ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                                .opacity(index < week.daysElapsed ? 1 : 0.4)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .disabled(index >= week.daysElapsed)
                    }
                }
                .frame(width: plot.width)
                .offset(y: plot.height - 6)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        onSelect(WeekChartScale.day(at: value.location.x / plot.width, daysElapsed: week.daysElapsed))
                    }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Spending, Monday to Sunday")
        .accessibilityValue(accessibilityValue(cumulative: cumulative))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onSelect(min(day + 1, week.daysElapsed - 1))
            case .decrement: onSelect(max(day - 1, 0))
            @unknown default: break
            }
        }
    }

    private func readout(cumulative: [Int]) -> some View {
        let behind = cumulative[day] > week.paceCents(throughDay: day)
        return VStack(spacing: 1) {
            Text(HistoryText.fullDayNames[day].uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(Theme.Colors.textSecondary)
            Text(MoneyFormatter.string(cents: week.dailyCents[day]))
                .font(.system(.title3, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(Theme.Colors.textPrimary)
                .contentTransition(.numericText())
            Text("\(MoneyFormatter.wholeDollars(cents: cumulative[day])) so far")
                .font(.caption.monospacedDigit())
                .foregroundStyle(behind ? Theme.Colors.coral : Theme.Colors.textSecondary)
        }
        .animation(Theme.Motion.standard, value: day)
    }

    private func accessibilityValue(cumulative: [Int]) -> String {
        "\(HistoryText.fullDayNames[day]): \(MoneyFormatter.string(cents: week.dailyCents[day])) spent, "
            + "\(MoneyFormatter.wholeDollars(cents: cumulative[day])) so far, budget \(MoneyFormatter.wholeDollars(cents: week.budgetCents))"
    }
}

/// The running total as a smooth line, from Monday's start to the last day
/// that has happened. Animatable, so switching weeks morphs the line.
struct SpendCurve: Shape {
    /// Heights (0 bottom, 1 top) at the end of each day, plus how far
    /// across the line reaches.
    struct Points: VectorArithmetic {
        var heights: [Double] = Array(repeating: 0, count: 7)
        var end: Double = 1

        init() {}

        init(week: SpendingHistory.Week) {
            let cumulative = week.cumulativeCents
            let last = week.daysElapsed - 1
            // Days still to come repeat today's total, so the line morphs
            // smoothly; they aren't drawn.
            heights = (0..<7).map { WeekChartScale.height(cumulative[min($0, last)], week: week) }
            end = week.daysElapsed == 7 ? 1 : WeekChartScale.x(day: last)
        }

        static var zero: Points { Points() }
        static func + (a: Points, b: Points) -> Points {
            var result = a
            result.heights = zip(a.heights, b.heights).map(+)
            result.end = a.end + b.end
            return result
        }
        static func - (a: Points, b: Points) -> Points {
            var result = a
            result.heights = zip(a.heights, b.heights).map(-)
            result.end = a.end - b.end
            return result
        }
        mutating func scale(by rhs: Double) {
            heights = heights.map { $0 * rhs }
            end *= rhs
        }
        var magnitudeSquared: Double { heights.reduce(end * end) { $0 + $1 * $1 } }
    }

    var points: Points

    var animatableData: Points {
        get { points }
        set { points = newValue }
    }

    /// The same line, closed down to the bottom for the soft fill under it.
    func area() -> some Shape {
        SpendArea(points: points)
    }

    func path(in rect: CGRect) -> Path {
        Self.curve(points: points, in: rect)
    }

    static func curve(points: Points, in rect: CGRect) -> Path {
        let anchors = vertices(points: points, in: rect)
        var path = Path()
        path.move(to: anchors[0])
        // Catmull-Rom through every point, as cubic curves.
        for i in 0..<(anchors.count - 1) {
            let p0 = anchors[max(i - 1, 0)], p1 = anchors[i], p2 = anchors[i + 1], p3 = anchors[min(i + 2, anchors.count - 1)]
            path.addCurve(
                to: p2,
                control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            )
        }
        return path
    }

    /// Monday's start, each day up to the line's end, then the end itself.
    static func vertices(points: Points, in rect: CGRect) -> [CGPoint] {
        func point(_ x: Double, _ height: Double) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.maxY - rect.height * height)
        }
        var result = [point(0, 0)]
        for day in 0..<7 where WeekChartScale.x(day: day) <= points.end + 0.0001 {
            result.append(point(WeekChartScale.x(day: day), points.heights[day]))
        }
        if points.end > WeekChartScale.x(day: 6) {
            result.append(point(points.end, points.heights[6]))
        }
        return result
    }
}

struct SpendArea: Shape {
    var points: SpendCurve.Points

    var animatableData: SpendCurve.Points {
        get { points }
        set { points = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = SpendCurve.curve(points: points, in: rect)
        let lastX = SpendCurve.vertices(points: points, in: rect).last?.x ?? rect.maxX
        path.addLine(to: CGPoint(x: lastX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Week strip

/// The last weeks as slim bars against a faint budget line. Tap one to
/// replay it.
private struct WeekStrip: View {
    let weeks: [SpendingHistory.Week]
    let selected: Date
    let onSelect: (Date) -> Void

    private let height: CGFloat = 46

    var body: some View {
        let top = max(weeks.map(\.spentCents).max() ?? 0, Int(Double(weeks.last?.budgetCents ?? 0) * 1.4), 1)
        VStack(spacing: Theme.Spacing.s) {
            ZStack(alignment: .bottom) {
                if let budget = weeks.last?.budgetCents {
                    Rectangle()
                        .fill(.clear)
                        .overlay(alignment: .top) {
                            Line()
                                .stroke(Theme.Colors.textSecondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                                .frame(height: 1)
                        }
                        .frame(height: height * CGFloat(budget) / CGFloat(top))
                }
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(weeks) { week in
                        let isSelected = week.start == selected
                        Button { onSelect(week.start) } label: {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isSelected ? Theme.Colors.textPrimary : (week.isOver ? Theme.Colors.coral : Theme.Colors.mint).opacity(0.7))
                                .frame(maxWidth: 22)
                                .frame(height: max(4, height * CGFloat(week.spentCents) / CGFloat(top)))
                                .frame(maxWidth: .infinity, maxHeight: height, alignment: .bottom)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(stripLabel(week))
                        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                    }
                }
            }
            .frame(height: height)
            HStack {
                Text(weeks.first.map { HistoryText.dayMonth($0.start) } ?? "")
                Spacer()
                Text(weeks.count > 1 ? "Tap a week · drag the chart" : "Drag the chart")
                Spacer()
                Text("Now")
            }
            .font(.caption2.weight(.medium))
            .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    private func stripLabel(_ week: SpendingHistory.Week) -> String {
        let name = week.isThisWeek ? "This week" : "Week of \(HistoryText.dayMonth(week.start))"
        return "\(name), \(MoneyFormatter.wholeDollars(cents: week.spentCents)), \(week.isOver ? "over budget" : "on budget")"
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

#Preview {
    HistoryView()
        .modelContainer(try! SharedModelContainer.inMemory())
}
