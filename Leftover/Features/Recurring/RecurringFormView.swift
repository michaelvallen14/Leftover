import SwiftUI
import SwiftData

/// Add or edit a recurring payment: name, amount, weekly or monthly, next due date.
struct RecurringFormView: View {
    enum Mode: Identifiable {
        case add
        case edit(RecurringPayment)

        var id: String {
            switch self {
            case .add: "add"
            case .edit(let payment): payment.id.uuidString
            }
        }
    }

    private enum Field { case name, amount }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var frequency: RecurringFrequency = .monthly
    @State private var nextDueDate = Date.now
    @State private var category: CategoryID = .subscriptions
    @Environment(\.categoryCatalog) private var catalog
    @FocusState private var focusedField: Field?

    private var amountCents: Int? {
        guard let cents = AmountParser.cents(from: amountText), cents > 0 else { return nil }
        return cents
    }

    private var canSave: Bool {
        amountCents != nil && !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name (e.g. Rent, Netflix)", text: $name)
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .name)
                    HStack {
                        Text("Amount")
                        Spacer()
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(Theme.Fonts.rowAmount)
                            .focused($focusedField, equals: .amount)
                    }
                    Picker("Repeats", selection: $frequency) {
                        ForEach(RecurringFrequency.allCases) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    DatePicker("Next due", selection: $nextDueDate, displayedComponents: .date)
                    Picker("Category", selection: $category) {
                        ForEach(catalog.all) { option in
                            Label(option.name, systemImage: option.systemImage).tag(option.id)
                        }
                    }
                } footer: {
                    Text(footer)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())
                .foregroundStyle(Theme.Colors.textPrimary)
            }
            .scrollContentBackground(.hidden)
            .appBackground()
            .navigationTitle(isEditing ? "Edit recurring" : "New recurring")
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
            .onAppear(perform: prefill)
        }
    }

    private var isEditing: Bool {
        if case .edit = mode { true } else { false }
    }

    private var footer: String {
        var text = "Added to your transactions on each due date."
        if frequency == .monthly, Calendar.current.component(.day, from: nextDueDate) > 28 {
            text += " In shorter months it falls on the last day."
        }
        if !catalog.countsTowardBudget(category) {
            text += " \(catalog.info(for: category).name) doesn't count toward your weekly budget."
        }
        return text
    }

    private func prefill() {
        switch mode {
        case .add:
            focusedField = .name
        case .edit(let payment):
            name = payment.name
            amountText = MoneyFormatter.editableString(cents: payment.amountCents)
            frequency = payment.frequency
            nextDueDate = payment.nextDueDate()
            category = payment.category
        }
    }

    private func save() {
        guard let amountCents else { return }
        let runner = RecurringRunner(context: context)
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        switch mode {
        case .add:
            context.insert(RecurringPayment(
                name: cleanName,
                amountCents: amountCents,
                frequency: frequency,
                category: category,
                firstDueDate: Calendar.current.startOfDay(for: nextDueDate)
            ))
        case .edit(let payment):
            payment.name = cleanName
            payment.amountCents = amountCents
            payment.category = category
            let dateChanged = !Calendar.current.isDate(nextDueDate, inSameDayAs: payment.nextDueDate())
            if dateChanged || frequency != payment.frequency {
                runner.reschedule(payment, nextDueDate: nextDueDate, frequency: frequency)
            }
        }
        // Anything due today (or earlier) is added straight away.
        _ = try? runner.addDuePayments()
        dismiss()
    }
}
