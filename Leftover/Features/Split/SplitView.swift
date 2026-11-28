import SwiftUI
import SwiftData

/// "Paid for a group": add people and how much each owes you.
/// Splits evenly (you included) until you type an amount yourself.
struct SplitView: View {
    let transaction: Transaction

    private struct Row: Identifiable {
        let id = UUID()
        var name: String
        var amountText: String
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Person.lastUsedAt, order: .reverse) private var knownPeople: [Person]

    @State private var rows: [Row] = []
    @State private var newName = ""
    @State private var splitEvenly = true
    @State private var loaded = false
    @FocusState private var addingName: Bool

    private var shareCents: [Int] {
        rows.map { AmountParser.cents(from: $0.amountText) ?? 0 }
    }

    private var myShareCents: Int {
        SplitCalculator.myShare(totalCents: transaction.amountCents, otherShares: shareCents)
    }

    private var canSave: Bool {
        rows.isEmpty || SplitCalculator.isValid(totalCents: transaction.amountCents, otherShares: shareCents)
    }

    /// Saved people not already in the split, for one-tap adding. While you
    /// type, only names with a word starting with your text ("sa" -> "Sam Wilson").
    private var suggestions: [Person] {
        let added = Set(rows.map { Person.key(for: $0.name) })
        let typed = Person.key(for: newName)
        return Array(knownPeople
            .filter { !added.contains($0.key) }
            .filter { typed.isEmpty || $0.key.split(separator: " ").contains { $0.hasPrefix(typed) } || $0.key.hasPrefix(typed) }
            .prefix(6))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text(transaction.merchant)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Spacer()
                        Text(MoneyFormatter.string(cents: transaction.amountCents))
                            .font(Theme.Fonts.rowAmount)
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                }
                .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))

                Section {
                    ForEach(rows) { row in
                        HStack(spacing: Theme.Spacing.m) {
                            Button {
                                remove(row.id)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(Theme.Colors.textSecondary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove \(row.name)")
                            Text(row.name)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Spacer()
                            TextField("0.00", text: amountBinding(for: row.id))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .font(Theme.Fonts.rowAmount)
                                .foregroundStyle(Theme.Colors.textPrimary)
                                .frame(maxWidth: 120)
                                .accessibilityLabel("\(row.name) owes")
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { rows[$0].id }.forEach(remove)
                    }

                    TextField(knownPeople.isEmpty ? "Add a name" : "Add a name (saved for next time)", text: $newName)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($addingName)
                        .onSubmit { add(newName) }

                    if !suggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Theme.Spacing.s) {
                                ForEach(suggestions) { person in
                                    Button { add(person.name) } label: {
                                        ChipLabel(title: person.name)
                                    }
                                    .buttonStyle(.borderless)
                                    .contextMenu {
                                        if person.shares.isEmpty {
                                            Button("Forget “\(person.name)”", systemImage: "trash", role: .destructive) {
                                                withAnimation(Theme.Motion.standard) {
                                                    try? SplitEditor(context: context).forget(person)
                                                }
                                            }
                                        } else {
                                            Text("Used in a split, so it's kept")
                                        }
                                    }
                                }
                            }
                        }
                        Text("Touch and hold a saved name to forget it.")
                            .font(Theme.Fonts.secondary)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                } header: {
                    Text("Who owes you")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))

                if !rows.isEmpty {
                    Section {
                        Toggle("Split evenly, including me", isOn: $splitEvenly.animation(Theme.Motion.standard))
                            .tint(Theme.Colors.mint)
                            .onChange(of: splitEvenly) { rebalanceIfEven() }
                        HStack {
                            Text("Your share")
                            Spacer()
                            Text(MoneyFormatter.string(cents: myShareCents))
                                .font(Theme.Fonts.rowAmount)
                                .contentTransition(.numericText())
                                .animation(Theme.Motion.standard, value: myShareCents)
                        }
                        .foregroundStyle(Theme.Colors.textPrimary)
                    } footer: {
                        if !canSave {
                            Text("Shares can't add up to more than you paid.")
                                .foregroundStyle(Theme.Colors.coral)
                        } else {
                            Text("Only your share counts toward your weekly budget.")
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .appBackground()
            .navigationTitle("Split")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
    }

    // MARK: - Actions

    /// Typing an amount yourself switches off the even split.
    private func amountBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: { rows.first { $0.id == id }?.amountText ?? "" },
            set: { newValue in
                guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
                rows[index].amountText = newValue
                splitEvenly = false
            }
        )
    }

    private func load() {
        guard !loaded else { return }
        let existing = transaction.splits.sorted { $0.createdAt < $1.createdAt }
        rows = existing.map {
            Row(name: $0.person?.name ?? "Someone", amountText: MoneyFormatter.editableString(cents: $0.amountCents))
        }
        if !existing.isEmpty {
            let even = SplitCalculator.evenShares(totalCents: transaction.amountCents, others: existing.count).others
            splitEvenly = existing.map(\.amountCents) == even
        } else {
            addingName = true
        }
        loaded = true
    }

    private func add(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !rows.contains(where: { Person.key(for: $0.name) == Person.key(for: trimmed) })
        else { newName = ""; return }
        withAnimation(Theme.Motion.standard) {
            rows.append(Row(name: trimmed, amountText: ""))
            rebalanceIfEven()
        }
        newName = ""
    }

    /// Takes a name out of this split (e.g. a typo). Nothing is saved until ✓.
    private func remove(_ id: UUID) {
        withAnimation(Theme.Motion.standard) {
            rows.removeAll { $0.id == id }
            rebalanceIfEven()
        }
    }

    private func rebalanceIfEven() {
        guard splitEvenly else { return }
        let even = SplitCalculator.evenShares(totalCents: transaction.amountCents, others: rows.count).others
        for index in rows.indices {
            rows[index].amountText = MoneyFormatter.editableString(cents: even[index])
        }
    }

    private func save() {
        let shares = zip(rows, shareCents).map { SplitEditor.ShareInput(name: $0.name, amountCents: $1) }
        try? SplitEditor(context: context).saveSplit(for: transaction, shares: shares)
        dismiss()
    }
}
