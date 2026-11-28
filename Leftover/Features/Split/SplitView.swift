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

    /// Recent people not already in the split, for one-tap adding.
    private var suggestions: [Person] {
        let added = Set(rows.map { Person.key(for: $0.name) })
        return Array(knownPeople.filter { !added.contains($0.key) }.prefix(6))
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
                        HStack {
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
                        rows.remove(atOffsets: offsets)
                        rebalanceIfEven()
                    }

                    TextField("Add a name", text: $newName)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($addingName)
                        .onSubmit { add(newName) }

                    if !suggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Theme.Spacing.s) {
                                ForEach(suggestions) { person in
                                    Button(person.name) { add(person.name) }
                                        .font(Theme.Fonts.secondary)
                                        .foregroundStyle(Theme.Colors.mint)
                                        .padding(.horizontal, Theme.Spacing.m - 4)
                                        .padding(.vertical, Theme.Spacing.xs + 2)
                                        .background(Theme.Colors.chipFill, in: Capsule())
                                        .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Who owes you")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))

                if !rows.isEmpty {
                    Section {
                        Toggle("Split evenly, including me", isOn: $splitEvenly)
                            .tint(Theme.Colors.mint)
                            .onChange(of: splitEvenly) { rebalanceIfEven() }
                        HStack {
                            Text("Your share")
                            Spacer()
                            Text(MoneyFormatter.string(cents: myShareCents))
                                .font(Theme.Fonts.rowAmount)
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
        rows.append(Row(name: trimmed, amountText: ""))
        newName = ""
        if splitEvenly { rebalanceIfEven() }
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
