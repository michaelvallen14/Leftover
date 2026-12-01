import SwiftUI
import SwiftData

/// Subscriptions (in the budget) and rent & bills (outside it) that log
/// themselves when they're due. Ones still waiting for an amount come first.
struct RecurringListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \RecurringPayment.name, animation: Theme.Motion.standard) private var payments: [RecurringPayment]
    @Environment(\.categoryCatalog) private var catalog

    @State private var editing: RecurringFormView.Mode?
    @State private var pendingDelete: RecurringPayment?

    var body: some View {
        Group {
            if payments.isEmpty {
                Text("No regular payments yet. Tap + to add rent, bills or a subscription.")
                    .multilineTextAlignment(.center)
                    .padding(Theme.Spacing.l)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                List {
                    group("Subscriptions", note: "Count in your weekly budget",
                          payments.filter { catalog.countsTowardBudget($0.category) })
                    group("Rent & bills", note: "Outside your weekly budget",
                          payments.filter { !catalog.countsTowardBudget($0.category) })
                }
                .capsuleList()
                .transition(.opacity)
            }
        }
        .animation(Theme.Motion.standard, value: payments.isEmpty)
        .appBackground()
        .navigationTitle("Recurring")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add", systemImage: "plus") { editing = .add(nil) }
            }
        }
        .sheet(item: $editing) { mode in
            RecurringFormView(mode: mode)
        }
        .confirmationDialog(
            "Delete this recurring payment?",
            isPresented: isConfirmingDelete,
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { payment in
            Button("Delete", role: .destructive) {
                withAnimation(Theme.Motion.standard) {
                    context.delete(payment)
                    try? context.save()
                }
            }
        } message: { _ in
            Text("Payments already added stay in your transactions.")
        }
    }

    @ViewBuilder
    private func group(_ title: String, note: String, _ items: [RecurringPayment]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items.sorted { $0.needsDetails && !$1.needsDetails }) { payment in
                    Button { editing = .edit(payment) } label: { row(payment) }
                        .capsuleRow()
                        .swipeActions(edge: .trailing) {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                pendingDelete = payment
                            }
                        }
                }
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    Text(title.uppercased())
                        .font(Theme.Fonts.sectionHeader)
                        .tracking(0.8)
                    Spacer()
                    Text(note)
                        .font(.footnote)
                        .textCase(nil)
                }
                .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
    }

    private func row(_ payment: RecurringPayment) -> some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            RowBadge(content: .category(payment.category))
            VStack(alignment: .leading, spacing: 2) {
                Text(payment.name)
                    .font(Theme.Fonts.rowTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(RecurringPreset.note(for: payment))
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(payment.needsDetails ? Theme.Colors.sand : Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Text(RecurringPreset.amountText(for: payment))
                .font(Theme.Fonts.rowAmountStrong)
                .foregroundStyle(payment.needsDetails ? Theme.Colors.textSecondary : Theme.Colors.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }

    private var isConfirmingDelete: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }
}
