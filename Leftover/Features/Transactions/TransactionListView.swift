import SwiftUI
import SwiftData

/// All transactions, grouped by day, with new Apple Pay taps in a
/// "To review" section at the top. Swipe left to delete: no question
/// first, just an Undo pill at the bottom for 5 seconds.
struct TransactionListView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \Transaction.date, order: .reverse, animation: Theme.Motion.standard) private var transactions: [Transaction]

    @State private var formMode: TransactionFormView.Mode?
    @State private var deleter: UndoableDelete?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let hidden = deleter?.pending?.id
        let grouping = TransactionGrouping(transactions.filter { $0.id != hidden })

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
            .overlay(alignment: .bottom) {
                if let pending = deleter?.pending {
                    undoPill(pending)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(Theme.Motion.standard, value: deleter?.pending)
        }
        .onAppear(perform: makeDeleter)
        // Leaving the tab or the app finishes the delete.
        .onDisappear { deleter?.finish() }
        .onChange(of: scenePhase) { if scenePhase != .active { deleter?.finish() } }
    }

    private func makeDeleter() {
        guard deleter == nil else { return }
        let context = context
        deleter = UndoableDelete { id in
            let descriptor = FetchDescriptor<Transaction>(predicate: #Predicate { $0.id == id })
            if let transaction = try? context.fetch(descriptor).first {
                try? TransactionLogger(context: context).delete(transaction)
                WidgetSnapshotWriter.refresh(context: context)
            }
        }
    }

    /// "Deleted Zambrero · Undo", floating above the tab bar.
    private func undoPill(_ pending: UndoableDelete.Pending) -> some View {
        HStack(spacing: Theme.Spacing.m) {
            Label("Deleted \(pending.name)", systemImage: "trash")
                .font(Theme.Fonts.secondary.weight(.medium))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
            Button("Undo") { deleter?.undo() }
                .font(Theme.Fonts.secondary.weight(.semibold))
                .foregroundStyle(Theme.Colors.mint)
                .frame(minHeight: 44)
        }
        .padding(.leading, Theme.Spacing.m + 2)
        .padding(.trailing, Theme.Spacing.m)
        .glassEffect(.regular, in: Capsule())
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.bottom, Theme.Spacing.s)
        .onAppear {
            AccessibilityNotification.Announcement("Deleted \(pending.name). Undo is available.").post()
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
            withAnimation(Theme.Motion.standard) {
                deleter?.delete(id: transaction.id, name: transaction.merchant)
            }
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
}

#Preview {
    TransactionListView()
        .environment(AppRouter())
        .modelContainer(try! SharedModelContainer.inMemory())
}
