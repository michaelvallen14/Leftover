import SwiftUI
import SwiftData

/// Rent, bills and subscriptions that log themselves when they're due.
struct RecurringListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \RecurringPayment.name, animation: Theme.Motion.standard) private var payments: [RecurringPayment]

    @State private var editing: RecurringFormView.Mode?
    @State private var pendingDelete: RecurringPayment?

    var body: some View {
        Group {
            if payments.isEmpty {
                Text("No recurring payments yet.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                List {
                    ForEach(payments) { payment in
                        Button { editing = .edit(payment) } label: { row(payment) }
                            .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    pendingDelete = payment
                                }
                            }
                    }
                }
                .scrollContentBackground(.hidden)
                .transition(.opacity)
            }
        }
        .animation(Theme.Motion.standard, value: payments.isEmpty)
        .appBackground()
        .navigationTitle("Recurring")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add", systemImage: "plus") { editing = .add }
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

    private func row(_ payment: RecurringPayment) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(payment.name)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text("\(payment.frequency.displayName) · next \(payment.nextDueDate().formatted(.dateTime.day().month(.abbreviated)))")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Text(MoneyFormatter.string(cents: payment.amountCents))
                .font(Theme.Fonts.rowAmount)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var isConfirmingDelete: Binding<Bool> {
        Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })
    }
}
