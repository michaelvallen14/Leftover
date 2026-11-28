import SwiftUI
import SwiftData

/// Everyone who owes you, with their total. "Paid" moves a person to
/// "Paid back" (kept for 7 days with Undo) instead of making them vanish,
/// so a mis-tap is easy to fix.
struct OwedView: View {
    @Environment(\.modelContext) private var context
    @Query(animation: Theme.Motion.standard) private var shares: [SplitShare]

    var body: some View {
        let all = shares.compactMap(\.owedShare)
        let owed = OwedCalculator.totals(all)
        let paidBack = OwedCalculator.recentlyPaid(all, now: .now)

        NavigationStack {
            Group {
                if owed.isEmpty && paidBack.isEmpty {
                    Text("Nobody owes you anything.")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                } else {
                    List {
                        if !owed.isEmpty {
                            Section {
                                ForEach(owed) { person in
                                    owedRow(person)
                                        .capsuleRow()
                                }
                            } header: {
                                sectionHeader("Total \(MoneyFormatter.string(cents: OwedCalculator.grandTotal(owed)))")
                            }
                        }

                        if !paidBack.isEmpty {
                            Section {
                                ForEach(paidBack) { payback in
                                    paidBackRow(payback)
                                        .capsuleRow()
                                }
                            } header: {
                                sectionHeader("Paid back")
                            }
                        }
                    }
                    .capsuleList()
                    .transition(.opacity)
                }
            }
            .animation(Theme.Motion.standard, value: owed.isEmpty && paidBack.isEmpty)
            .appBackground(.owed, glides: true)
            .navigationTitle("Owed")
        }
    }

    /// Name and total, then what it's for:
    ///   Sam                  $55.00  [Paid]
    ///   Padel Club   $30.00
    ///   Grill'd      $25.00
    private func owedRow(_ person: PersonOwed) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m - 4) {
            RowBadge(content: .person(person.name))
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack {
                    Text(person.name)
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: Theme.Spacing.s)
                    Text(MoneyFormatter.string(cents: person.totalCents))
                        .font(Theme.Fonts.rowAmountStrong)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .contentTransition(.numericText())
                }
                ForEach(Array(person.items.enumerated()), id: \.offset) { _, item in
                    HStack {
                        Text(item.label)
                            .lineLimit(1)
                        Spacer(minLength: Theme.Spacing.s)
                        Text(MoneyFormatter.string(cents: item.amountCents))
                            .monospacedDigit()
                    }
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .padding(.top, Theme.Spacing.s + 2)
            .accessibilityElement(children: .combine)
            Button {
                withAnimation(Theme.Motion.standard) {
                    _ = try? SplitEditor(context: context).markPaidBack(personKey: person.personKey)
                }
            } label: {
                ChipLabel(title: "Paid", systemImage: "checkmark")
            }
            .buttonStyle(.borderless)
            .padding(.top, Theme.Spacing.s)
            .accessibilityLabel("Mark \(person.name) as paid back")
        }
    }

    private func paidBackRow(_ payback: PaidBack) -> some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            RowBadge(content: .person(payback.name))
            VStack(alignment: .leading, spacing: 2) {
                Text(payback.name)
                    .font(Theme.Fonts.rowTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(payback.paidAt.formatted(.relative(presentation: .named)).capitalizedFirst)
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Text(MoneyFormatter.string(cents: payback.totalCents))
                .font(Theme.Fonts.rowAmountStrong)
                .foregroundStyle(Theme.Colors.textSecondary)
            Button {
                withAnimation(Theme.Motion.standard) {
                    try? SplitEditor(context: context).undoPaidBack(personKey: payback.personKey, paidAt: payback.paidAt)
                }
            } label: {
                ChipLabel(title: "Undo", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Undo, \(payback.name) still owes you")
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Theme.Fonts.sectionHeader)
            .tracking(0.8)
            .foregroundStyle(Theme.Colors.textSecondary)
            .contentTransition(.numericText())
    }
}

private extension String {
    /// "2 minutes ago" -> "2 minutes ago", "now" -> "Now".
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
