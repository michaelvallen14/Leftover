import SwiftUI
import SwiftData

/// Everyone who owes you, with their total. One tap marks someone paid back.
struct OwedView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<SplitShare> { !$0.isPaid }) private var unpaid: [SplitShare]

    var body: some View {
        let owed = OwedCalculator.totals(unpaid.compactMap(\.owedShare))

        NavigationStack {
            Group {
                if owed.isEmpty {
                    Text("Nobody owes you anything.")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            ForEach(owed) { person in
                                row(person)
                                    .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
                            }
                        } header: {
                            Text("Total \(MoneyFormatter.string(cents: OwedCalculator.grandTotal(owed)))")
                                .font(Theme.Fonts.sectionHeader)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .appBackground()
            .navigationTitle("Owed")
        }
    }

    private func row(_ person: PersonOwed) -> some View {
        HStack(spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(person.name)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(person.paymentCount == 1 ? "1 payment" : "\(person.paymentCount) payments")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer()
            Text(MoneyFormatter.string(cents: person.totalCents))
                .font(Theme.Fonts.rowAmount)
                .foregroundStyle(Theme.Colors.textPrimary)
            Button {
                try? SplitEditor(context: context).markPaidBack(personKey: person.personKey)
            } label: {
                Label("Paid", systemImage: "checkmark")
                    .font(Theme.Fonts.secondary.weight(.medium))
                    .foregroundStyle(Theme.Colors.mint)
                    .padding(.horizontal, Theme.Spacing.m - 4)
                    .padding(.vertical, Theme.Spacing.xs + 2)
                    .background(Theme.Colors.chipFill, in: Capsule())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Mark \(person.name) as paid back")
        }
        .padding(.vertical, Theme.Spacing.xs)
    }
}
