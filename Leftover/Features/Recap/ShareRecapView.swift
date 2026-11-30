import SwiftUI

/// The three share-card looks.
nonisolated enum RecapCardStyle: String, CaseIterable, Identifiable, Sendable {
    case lefty, chart, receipt
    var id: String { rawValue }
    var title: String {
        switch self {
        case .lefty: "Lefty"
        case .chart: "Chart"
        case .receipt: "Receipt"
        }
    }
}

/// Words on the share card, with dollar amounts swapped for percentages
/// when "Hide dollar amounts" is on.
nonisolated struct RecapCardText: Equatable, Sendable {
    let recap: WeeklyRecap
    let hidesAmounts: Bool

    private var percentUsed: Int { Int((recap.week.fractionUsed * 100).rounded()) }

    /// "$90 under" / "Over by $160" / "Under budget" / "Over budget".
    var big: String {
        let week = recap.week
        if hidesAmounts { return week.isOver ? "Over budget" : "Under budget" }
        let difference = MoneyFormatter.wholeDollars(cents: abs(week.remainingCents))
        return week.isOver ? "Over by \(difference)" : "\(difference) under"
    }

    /// "Spent $760 of $850" / "Spent 89% of my budget".
    var spent: String {
        hidesAmounts
            ? "Spent \(percentUsed)% of my budget"
            : "Spent \(MoneyFormatter.wholeDollars(cents: recap.week.spentCents)) of \(MoneyFormatter.wholeDollars(cents: recap.week.budgetCents))"
    }

    /// The Chart card's large figure.
    var total: String {
        hidesAmounts ? "\(percentUsed)%" : MoneyFormatter.wholeDollars(cents: recap.week.spentCents)
    }

    /// A receipt amount: "$296.00", or its share of the week's spending.
    func amount(_ cents: Int) -> String {
        guard hidesAmounts else { return MoneyFormatter.string(cents: cents) }
        let spent = max(recap.week.spentCents, 1)
        return "\(Int((Double(cents) / Double(spent) * 100).rounded()))%"
    }

    var streakLine: String {
        switch recap.streak {
        case 0: "Fresh start next week"
        case 1: "1 week under budget"
        default: "\(recap.streak) weeks under budget"
        }
    }
}

/// Pick a card look, optionally hide the amounts, and share the card as
/// a 1080 × 1920 image (Instagram Stories size) through the share sheet.
struct ShareRecapView: View {
    let recap: WeeklyRecap

    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dismiss) private var dismiss
    @State private var style: RecapCardStyle = .lefty
    @State private var hidesAmounts = false
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.m) {
                card
                    .frame(width: 270, height: 480)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 14)
                    .animation(Theme.Motion.standard, value: style)
                    .animation(Theme.Motion.standard, value: hidesAmounts)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Share card preview")

                Picker("Card style", selection: $style) {
                    ForEach(RecapCardStyle.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 300)

                Toggle("Hide dollar amounts", isOn: $hidesAmounts)
                    .tint(Theme.Colors.mint)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(maxWidth: 300)

                Spacer(minLength: 0)

                if let image {
                    ShareLink(
                        item: Image(uiImage: image),
                        preview: SharePreview("My week on Leftover", image: Image(uiImage: image))
                    ) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .foregroundStyle(Theme.Colors.onMint)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .tint(Theme.Colors.mint)
                }
            }
            .padding(Theme.Spacing.m)
            .appBackground()
            .navigationTitle("Share my week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .task(id: "\(style.rawValue)-\(hidesAmounts)") { render() }
        }
    }

    private var card: some View {
        RecapCard(recap: recap, style: style, text: RecapCardText(recap: recap, hidesAmounts: hidesAmounts),
                  lines: recap.receiptLines { catalog.info(for: $0).name })
    }

    /// The card at 4× its on-screen size: 1080 × 1920.
    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: card.frame(width: 270, height: 480))
        renderer.scale = 4
        image = renderer.uiImage
    }
}

/// The share card itself, 270 × 480 points. Always dark (or paper for the
/// receipt) whatever the phone's appearance, so it looks the same everywhere.
struct RecapCard: View {
    let recap: WeeklyRecap
    let style: RecapCardStyle
    let text: RecapCardText
    let lines: [(name: String, cents: Int)]

    var body: some View {
        Group {
            switch style {
            case .lefty: leftyCard
            case .chart: chartCard
            case .receipt: receiptCard
            }
        }
        .frame(width: 270, height: 480)
        .environment(\.colorScheme, .dark)
    }

    private var eyebrow: String { HistoryText.eyebrow(for: recap.week).replacingOccurrences(of: "THIS WEEK · ", with: "") }
    private var accent: Color { recap.week.isOver ? Color(hex: TextInk.coralDark) : Color(hex: TextInk.mintDark) }

    private var leftyCard: some View {
        VStack(spacing: 0) {
            Text("WEEK OF \(eyebrow)")
                .font(.system(size: 10, weight: .bold)).tracking(1.6)
                .foregroundStyle(.white.opacity(0.65))
            AvatarView(mood: recap.mood, size: 120)
                .padding(.top, 40)
            Text(text.big)
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6).lineLimit(1)
                .padding(.top, 40)
            Text(text.spent)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.top, 6)
            Text(recap.quote)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.top, 14)
            Spacer(minLength: 0)
            Text("LEFTOVER")
                .font(.system(size: 11, weight: .bold)).tracking(1.2)
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                Color(hex: 0x070B18)
                RadialGradient(colors: [Theme.avatarAurora(for: recap.mood).core.opacity(0.55), .clear],
                               center: UnitPoint(x: 0.5, y: 0.38), startRadius: 0, endRadius: 240)
            }
        }
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("MY WEEK · \(eyebrow)")
                    .font(.system(size: 10, weight: .bold)).tracking(1.6)
                    .foregroundStyle(.white.opacity(0.65))
                Text(text.total)
                    .font(.system(size: 46, weight: .light, design: .rounded))
                    .foregroundStyle(.white)
                Text(text.big)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                Text(recap.quote)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.top, 6)
            }
            .padding(.horizontal, 22)
            .padding(.top, 26)
            ZStack(alignment: .bottom) {
                RecapCurve(week: recap.week, ink: accent, showsLabel: false)
                // Bottom right, clear of the line, which starts bottom left.
                HStack(alignment: .center, spacing: 10) {
                    Spacer()
                    Text("LEFTOVER")
                        .font(.system(size: 11, weight: .bold)).tracking(1.2)
                        .foregroundStyle(.white.opacity(0.55))
                    AvatarView(mood: recap.mood, size: 44)
                }
                .padding(16)
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            ZStack {
                Color(hex: 0x081517)
                RadialGradient(colors: [Color(hex: 0x1E6A57), .clear], center: UnitPoint(x: 0.9, y: 0), startRadius: 0, endRadius: 260)
            }
        }
    }

    private var receiptCard: some View {
        let ink = Color(hex: 0x1B1F24)
        let faint = Color(hex: 0x5A6068)
        let mono = { (size: CGFloat, weight: Font.Weight) in Font.system(size: size, weight: weight, design: .monospaced) }
        return VStack(spacing: 7) {
            Text("LEFTOVER").font(mono(13, .bold)).tracking(2).foregroundStyle(ink)
            Text("WEEK \(eyebrow)").font(mono(11, .medium)).foregroundStyle(faint)
            dashed
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                receiptRow(line.name.uppercased(), text.amount(line.cents), font: mono(11, .medium), color: ink)
            }
            dashed
            receiptRow("SPENT", text.hidesAmounts ? text.total : MoneyFormatter.string(cents: recap.week.spentCents), font: mono(11, .bold), color: ink)
            receiptRow("BUDGET", text.hidesAmounts ? "100%" : MoneyFormatter.string(cents: recap.week.budgetCents), font: mono(11, .medium), color: faint)
            receiptRow(recap.week.isOver ? "OVER" : "LEFTOVER",
                       text.hidesAmounts ? "\(abs(100 - Int((recap.week.fractionUsed * 100).rounded())))%" : MoneyFormatter.string(cents: abs(recap.week.remainingCents)),
                       font: mono(13, .bold), color: recap.week.isOver ? Color(hex: TextInk.coralLight) : Color(hex: TextInk.mintLight))
            dashed
            HStack(spacing: 8) {
                AvatarView(mood: recap.mood, size: 24)
                Text(recap.week.isOver ? "LEFTY IS NOT AMUSED" : "LEFTY APPROVES").font(mono(11, .medium)).foregroundStyle(faint)
            }
            Text(text.streakLine.uppercased()).font(mono(10, .medium)).foregroundStyle(faint)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .background(Color(hex: 0xFBF9F4))
        .shadow(color: .black.opacity(0.18), radius: 12, y: 8)
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: 0xE9E4DA))
    }

    private var dashed: some View {
        Line()
            .stroke(Color(hex: 0x9AA0A8), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .frame(height: 1)
            .padding(.vertical, 3)
    }

    private func receiptRow(_ name: String, _ value: String, font: Font, color: Color) -> some View {
        HStack {
            Text(name).lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            Text(value)
        }
        .font(font)
        .foregroundStyle(color)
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
