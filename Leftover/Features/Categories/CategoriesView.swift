import SwiftUI
import SwiftData

/// Settings › Categories: your own categories (add, edit, delete) above the
/// 9 built-in ones, which can't be changed so rules keep working.
struct CategoriesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CustomCategory.createdAt, animation: Theme.Motion.standard) private var custom: [CustomCategory]

    @State private var editing: CategoryFormView.Mode?
    @State private var pendingDelete: CustomCategory?

    var body: some View {
        List {
            Section {
                ForEach(custom) { category in
                    Button { editing = .edit(category) } label: {
                        row(category.info, chevron: true)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = category }
                    }
                }
                Button { editing = .add } label: {
                    Label("New category", systemImage: "plus")
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.mint)
                }
            } header: {
                header("Yours")
            } footer: {
                if !custom.isEmpty {
                    Text("Swipe left to delete. Its transactions move to Other.")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .listRowBackground(GroupedRowFill())

            Section {
                ForEach(CategoryCatalog.builtIns) { info in
                    row(info, chevron: false)
                }
            } header: {
                header("Built in")
            } footer: {
                Text("Built-in categories can't be changed, so Leftover's rules keep working.")
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .listRowBackground(GroupedRowFill())
        }
        .scrollContentBackground(.hidden)
        .appBackground()
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { CategoryFormView(mode: $0) }
        .confirmationDialog(
            deleteTitle,
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { category in
            Button("Delete", role: .destructive) {
                withAnimation(Theme.Motion.standard) { try? CategoryEditor(context: context).delete(category) }
            }
        } message: { category in
            Text(deleteMessage(for: category))
        }
    }

    private func row(_ info: CategoryInfo, chevron: Bool) -> some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            RowBadge(content: .category(info.id), size: 32)
            Text(info.name)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
            if !info.countsTowardBudget {
                Text("Not in budget")
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Theme.Fonts.sectionHeader)
            .tracking(0.8)
            .foregroundStyle(Theme.Colors.textSecondary)
    }

    private var deleteTitle: String {
        pendingDelete.map { "Delete \($0.name)?" } ?? "Delete?"
    }

    private func deleteMessage(for category: CustomCategory) -> String {
        let count = (try? CategoryEditor(context: context).transactionCount(for: category)) ?? 0
        switch count {
        case 0: return "No transactions use it."
        case 1: return "Its 1 transaction moves to Other."
        default: return "Its \(count) transactions move to Other."
        }
    }
}
