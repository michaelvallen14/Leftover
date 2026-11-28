import SwiftUI
import SwiftData

/// All transactions, grouped by day, with new Apple Pay taps in a
/// "To review" section at the top.
struct TransactionListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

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
                } else {
                    list(grouping)
                }
            }
            .appBackground()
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
                Button("Delete", role: .destructive) { try? logger.delete(transaction) }
            }
        }
    }

    private func list(_ grouping: TransactionGrouping) -> some View {
        List {
            if !grouping.toReview.isEmpty {
                Section {
                    ForEach(grouping.toReview) { transaction in
                        row(transaction)
                            .swipeActions(edge: .leading) {
                                Button("Reviewed", systemImage: "checkmark") {
                                    try? logger.markReviewed(transaction)
                                }
                                .tint(Theme.Colors.mint)
                            }
                    }
                } header: {
                    sectionHeader("To review")
                }
            }

            ForEach(grouping.days) { section in
                Section {
                    ForEach(section.transactions) { row($0) }
                } header: {
                    sectionHeader(DayFormatter.title(for: section.day))
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func row(_ transaction: Transaction) -> some View {
        Button {
            formMode = .edit(transaction)
        } label: {
            TransactionRow(transaction: transaction)
        }
        .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                pendingDelete = transaction
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(Theme.Fonts.sectionHeader)
            .foregroundStyle(Theme.Colors.textSecondary)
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
        .modelContainer(try! SharedModelContainer.inMemory())
}
