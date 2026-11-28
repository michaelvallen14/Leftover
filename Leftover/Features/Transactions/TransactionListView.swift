import SwiftUI
import SwiftData

/// All transactions, grouped by day, with new Apple Pay taps in a
/// "To review" section at the top.
struct TransactionListView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \Transaction.date, order: .reverse, animation: Theme.Motion.standard) private var transactions: [Transaction]

    @State private var formMode: TransactionFormView.Mode?
    @State private var pendingDelete: Transaction?

    private var logger: TransactionLogger { TransactionLogger(context: context) }

    var body: some View {
        let grouping = TransactionGrouping(transactions)

        NavigationStack {
            Group {
                if grouping.isEmpty {
                    Text("No transactions yet.")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                } else {
                    list(grouping)
                        .transition(.opacity)
                }
            }
            .animation(Theme.Motion.standard, value: grouping.isEmpty)
            .appBackground(.transactions, glides: true)
            .navigationTitle("Transactions")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add", systemImage: "plus") { formMode = .add }
                }
            }
            .sheet(item: $formMode) { mode in
                TransactionFormView(mode: mode)
            }
            .confirmationDialog(
                "Delete this transaction?",
                isPresented: isConfirmingDelete,
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { transaction in
                Button("Delete", role: .destructive) {
                    withAnimation(Theme.Motion.standard) { try? logger.delete(transaction) }
                }
            }
        }
    }

    private func list(_ grouping: TransactionGrouping) -> some View {
        List {
            if !grouping.toReview.isEmpty {
                Section {
                    ForEach(grouping.toReview) { reviewRow($0) }
                } header: {
                    sectionHeader("To review · \(grouping.toReview.count)")
                }
            }

            ForEach(grouping.days) { section in
                Section {
                    ForEach(section.transactions) { row($0) }
                } header: {
                    sectionHeader("\(DayFormatter.title(for: section.day)) · \(MoneyFormatter.string(cents: section.totalCents))")
                }
            }
        }
        .capsuleList()
    }

    private func row(_ transaction: Transaction) -> some View {
        Button {
            formMode = .edit(transaction)
        } label: {
            TransactionRow(transaction: transaction)
        }
        .capsuleRow()
        .swipeActions(edge: .leading) { splitAction(transaction) }
        .swipeActions(edge: .trailing) { deleteAction(transaction) }
    }

    /// Swipe right on any transaction to split it with a group.
    private func splitAction(_ transaction: Transaction) -> some View {
        Button("Split", systemImage: "person.2") {
            router.openSplit(for: transaction.id)
        }
        .tint(Theme.Colors.mint)
    }

    /// A "To review" row: tap the details to edit, tap the chip to accept.
    private func reviewRow(_ transaction: Transaction) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Button {
                formMode = .edit(transaction)
            } label: {
                TransactionRow(transaction: transaction)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ReviewChip(
                transaction: transaction,
                onAccept: { try? CategoryReview(context: context).accept(transaction) },
                onChoose: { formMode = .edit(transaction) }
            )
        }
        .capsuleRow()
        .swipeActions(edge: .leading) { splitAction(transaction) }
        .swipeActions(edge: .trailing) { deleteAction(transaction) }
    }

    private func deleteAction(_ transaction: Transaction) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            pendingDelete = transaction
        }
    }

    /// "TODAY · $82.00": small capitals above each group.
    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Theme.Fonts.sectionHeader)
            .tracking(0.8)
            .foregroundStyle(Theme.Colors.textSecondary)
            .contentTransition(.numericText())
    }

    private var isConfirmingDelete: Binding<Bool> {
        Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )
    }
}

#Preview {
    TransactionListView()
        .environment(AppRouter())
        .modelContainer(try! SharedModelContainer.inMemory())
}
