import SwiftUI
import SwiftData

/// All transactions, grouped by day, with new Apple Pay taps in a
/// "To review" section at the top. Swipe left to delete: no question
/// first, just an Undo pill at the bottom for 5 seconds. The filter button
/// shows one category at a time.
struct TransactionListView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Query(sort: \Transaction.date, order: .reverse, animation: Theme.Motion.standard) private var transactions: [Transaction]

    @State private var formMode: TransactionFormView.Mode?
    @State private var deleter: UndoableDelete?
    /// Nil = every category.
    @State private var filter: CategoryID?
    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let hidden = deleter?.pending?.id
        let shown = transactions.filter { $0.id != hidden && CategoryFilter.matches($0.category, filter: filter) }
        let grouping = TransactionGrouping(shown)
        let items = transactions.map { CategoryFilter.Item(category: $0.category, date: $0.date, myShareCents: $0.myShareCents) }
        let weekTotals = CategoryFilter.weekTotals(items, now: .now)

        NavigationStack {
            Group {
                if grouping.isEmpty && filter != nil {
                    VStack(spacing: Theme.Spacing.m) {
                        filterTag(weekTotal: 0)
                        Text("No \(catalog.info(for: filter!).name) payments yet.")
                            .font(Theme.Fonts.body)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.horizontal, Theme.Spacing.m)
                    .transition(.opacity)
                } else if grouping.isEmpty {
                    Text("No transactions yet.")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                } else {
                    list(grouping, weekTotal: filter.map { weekTotals[$0] ?? 0 })
                        .transition(.opacity)
                }
            }
            .animation(Theme.Motion.standard, value: grouping.isEmpty)
            .animation(Theme.Motion.standard, value: filter)
            .appBackground(.transactions, glides: true)
            .navigationTitle("Transactions")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    filterMenu(items: items, weekTotals: weekTotals)
                }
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

    /// Every category in use, with what was spent in it this week.
    private func filterMenu(items: [CategoryFilter.Item], weekTotals: [CategoryID: Int]) -> some View {
        Menu {
            Button { filter = nil } label: {
                Label("All categories", systemImage: filter == nil ? "checkmark" : "line.3.horizontal.decrease")
            }
            Section("This week") {
                ForEach(CategoryFilter.menuCategories(items, catalog: catalog)) { info in
                    Button { filter = info.id } label: {
                        Label {
                            Text(info.name)
                            Text(MoneyFormatter.string(cents: weekTotals[info.id] ?? 0))
                        } icon: {
                            Image(systemName: filter == info.id ? "checkmark" : info.systemImage)
                        }
                    }
                }
            }
        } label: {
            Label("Filter by category", systemImage: filter == nil
                  ? "line.3.horizontal.decrease"
                  : "line.3.horizontal.decrease.circle.fill")
        }
        .accessibilityValue(filter.map { catalog.info(for: $0).name } ?? "All categories")
    }

    /// "🍴 Food & Drink ✕" with this week's total; tap to show everything again.
    private func filterTag(weekTotal: Int) -> some View {
        let info = catalog.info(for: filter ?? CategoryID(.other))
        return HStack {
            Button { filter = nil } label: {
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: info.systemImage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color(hex: info.colorHex)))
                    Text(info.name)
                        .font(Theme.Fonts.secondary.weight(.semibold))
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .padding(.leading, 5)
                .padding(.trailing, Theme.Spacing.m - 4)
                .frame(minHeight: 36)
                .background(Capsule().fill(Theme.Colors.chipFill))
                .overlay(Capsule().strokeBorder(Theme.Colors.hairline, lineWidth: Theme.hairlineWidth))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Showing \(info.name). Show all categories")
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("This week")
                    .font(.caption2)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Text(MoneyFormatter.string(cents: weekTotal))
                    .font(Theme.Fonts.rowAmountStrong)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func list(_ grouping: TransactionGrouping, weekTotal: Int?) -> some View {
        List {
            if let weekTotal {
                filterTag(weekTotal: weekTotal)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: Theme.Spacing.s, bottom: 0, trailing: Theme.Spacing.s))
            }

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
