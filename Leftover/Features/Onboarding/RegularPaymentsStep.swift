import SwiftUI
import SwiftData

/// Setup's "What do you pay regularly?" page: tap common subscriptions and
/// bills to add them, or "Other" for anything not listed. Each tap opens the
/// add sheet, where "Not sure yet" saves just the name for later.
struct RegularPaymentsStep: View {
    @Query(sort: \RecurringPayment.createdAt) private var payments: [RecurringPayment]
    @State private var editing: RecurringFormView.Mode?

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            group(
                "Subscriptions", note: "count in your weekly budget", noteColor: Theme.Colors.mint,
                presets: RecurringPreset.subscriptions, otherCategory: .subscriptions
            )
            group(
                "Rent & bills", note: "outside your weekly budget", noteColor: Theme.Colors.sand,
                presets: RecurringPreset.bills, otherCategory: .rentAndBills
            )
            if !payments.isEmpty {
                addedList
                    .transition(.opacity)
            }
        }
        .animation(Theme.Motion.standard, value: payments.count)
        .sheet(item: $editing) { mode in
            RecurringFormView(mode: mode)
        }
    }

    private func group(
        _ title: String, note: String, noteColor: Color,
        presets: [RecurringPreset], otherCategory: CategoryID
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.uppercased())
                    .font(Theme.Fonts.sectionHeader)
                    .tracking(0.9)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(noteColor)
            }
            .padding(.horizontal, 4)
            ChipFlow(spacing: 8) {
                ForEach(presets) { preset in
                    let saved = RecurringPreset.match(preset, in: payments)
                    chip(preset.name, isOn: saved != nil) {
                        editing = saved.map { .edit($0) } ?? .add(preset)
                    }
                }
                chip("Other", isOn: false, symbol: "plus") {
                    editing = .add(RecurringPreset(
                        name: "", category: otherCategory,
                        kind: .exact, frequency: .monthly
                    ))
                }
            }
        }
    }

    private func chip(_ title: String, isOn: Bool, symbol: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol ?? (isOn ? "checkmark" : "plus"))
                .font(Theme.Fonts.body.weight(.medium))
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(Capsule().fill(isOn ? Theme.Colors.mint.opacity(0.16) : Theme.Colors.cardFill))
                .overlay(Capsule().strokeBorder(isOn ? Theme.Colors.mint.opacity(0.8) : Theme.Colors.hairline, lineWidth: isOn ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? "\(title), added. Edit" : (symbol == nil ? "Add \(title)" : "Add another"))
    }

    /// What's been added, with amounts; tap one to change it.
    private var addedList: some View {
        VStack(spacing: 0) {
            ForEach(Array(payments.enumerated()), id: \.element.id) { index, payment in
                if index > 0 { Divider().padding(.leading, Theme.Spacing.m) }
                Button { editing = .edit(payment) } label: {
                    HStack(spacing: Theme.Spacing.s) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(payment.name)
                                .font(Theme.Fonts.rowTitle)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(RecurringPreset.note(for: payment))
                                .font(Theme.Fonts.rowDetail)
                                .foregroundStyle(payment.needsDetails ? Theme.Colors.sand : Theme.Colors.textSecondary)
                        }
                        Spacer(minLength: Theme.Spacing.s)
                        Text(RecurringPreset.amountText(for: payment))
                            .font(Theme.Fonts.rowAmountStrong)
                            .foregroundStyle(payment.needsDetails ? Theme.Colors.textSecondary : Theme.Colors.textPrimary)
                    }
                    .padding(.horizontal, Theme.Spacing.m)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Text(footer)
                .font(Theme.Fonts.rowDetail)
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.m)
        }
        .background(CardFill(cornerRadius: Theme.Radius.card))
    }

    private var footer: String {
        let waiting = payments.filter(\.needsDetails).count
        return waiting == 0
            ? "Tap one to change it. They're all in Settings › Recurring too."
            : "\(waiting) to fill in later, in Settings › Recurring."
    }
}

/// Lays chips out in rows, wrapping to the next line when one doesn't fit.
struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let added = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += added
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}
