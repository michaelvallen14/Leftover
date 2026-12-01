import SwiftUI
import SwiftData

/// Add or edit a regular payment: name, whether the amount is fixed, varies
/// or isn't known yet, how often, next due date and category.
struct RecurringFormView: View {
    enum Mode: Identifiable {
        case add(RecurringPreset?)
        case edit(RecurringPayment)

        var id: String {
            switch self {
            case .add(let preset): "add-\(preset?.name ?? "")"
            case .edit(let payment): payment.id.uuidString
            }
        }
    }

    private enum Field { case name, amount }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var kind: RecurringAmountKind = .exact
    @State private var amountText = ""
    @State private var frequency: RecurringFrequency = .monthly
    @State private var nextDueDate = Date.now
    @State private var category: CategoryID = .subscriptions
    @State private var confirmingDelete = false
    @Environment(\.categoryCatalog) private var catalog
    @FocusState private var focusedField: Field?

    private var amountCents: Int? {
        guard let cents = AmountParser.cents(from: amountText), cents > 0 else { return nil }
        return cents
    }

    private var hasName: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    private var canSave: Bool {
        hasName && (kind == .unknown || amountCents != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name (e.g. Rent, Netflix)", text: $name)
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .name)
                } footer: {
                    Text(budgetNote)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())
                .foregroundStyle(Theme.Colors.textPrimary)

                Section {
                    Picker("The amount", selection: $kind.animation(Theme.Motion.standard)) {
                        ForEach(RecurringAmountKind.allCases) { Text($0.choiceLabel).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                } header: {
                    Text("The amount")
                } footer: {
                    Text(kind.help)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())

                if kind != .unknown {
                    Section {
                        HStack {
                            Text(kind == .estimate ? "Usual amount" : "Amount")
                            Spacer()
                            TextField("0.00", text: $amountText)
                                .amountInput($amountText)
                                .multilineTextAlignment(.trailing)
                                .font(Theme.Fonts.rowAmount)
                                .focused($focusedField, equals: .amount)
                        }
                        Picker("Repeats", selection: $frequency) {
                            ForEach(RecurringFrequency.allCases) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        DatePicker("Next due", selection: $nextDueDate, displayedComponents: .date)
                    } footer: {
                        Text(scheduleNote)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    .listRowBackground(GroupedRowFill())
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .transition(.opacity)
                }

                Section {
                    Picker("Category", selection: $category) {
                        ForEach(catalog.all) { option in
                            Label(option.name, systemImage: option.systemImage).tag(option.id)
                        }
                    }
                }
                .listRowBackground(GroupedRowFill())
                .foregroundStyle(Theme.Colors.textPrimary)

                if isEditing {
                    Section {
                        Button("Delete", role: .destructive) { confirmingDelete = true }
                            .frame(maxWidth: .infinity)
                    }
                    .listRowBackground(GroupedRowFill())
                }
            }
            .scrollContentBackground(.hidden)
            .appBackground()
            .navigationTitle(title)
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
            .confirmationDialog("Delete \(name)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive, action: delete)
            } message: {
                Text("Payments already added stay in your transactions.")
            }
            .onAppear(perform: prefill)
        }
    }

    private var isEditing: Bool {
        if case .edit = mode { true } else { false }
    }

    private var title: String {
        switch mode {
        case .add(let preset?) where !preset.name.isEmpty: preset.name
        case .add: "New regular payment"
        case .edit: "Edit"
        }
    }

    private var budgetNote: String {
        catalog.countsTowardBudget(category)
            ? "\(catalog.info(for: category).name) count toward your weekly budget."
            : "\(catalog.info(for: category).name) sit outside your weekly budget, but Leftover keeps track of them."
    }

    private var scheduleNote: String {
        var text = "Added to your transactions on each due date."
        if frequency != .weekly, Calendar.current.component(.day, from: nextDueDate) > 28 {
            text += " In shorter months it falls on the last day."
        }
        return text
    }

    private func prefill() {
        switch mode {
        case .add(let preset):
            if let preset {
                name = preset.name
                kind = preset.kind
                frequency = preset.frequency
                category = preset.category
                focusedField = preset.name.isEmpty ? .name : (preset.kind == .unknown ? nil : .amount)
            } else {
                focusedField = .name
            }
        case .edit(let payment):
            name = payment.name
            kind = payment.amountKind
            amountText = payment.needsDetails ? "" : MoneyFormatter.editableString(cents: payment.amountCents)
            frequency = payment.frequency
            nextDueDate = payment.needsDetails ? .now : payment.nextDueDate()
            category = payment.category
        }
    }

    private func save() {
        let runner = RecurringRunner(context: context)
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cents = kind == .unknown ? 0 : (amountCents ?? 0)

        switch mode {
        case .add:
            context.insert(RecurringPayment(
                name: cleanName,
                amountCents: cents,
                frequency: frequency,
                category: category,
                firstDueDate: Calendar.current.startOfDay(for: nextDueDate),
                amountKind: kind
            ))
        case .edit(let payment):
            let wasWaiting = payment.needsDetails
            payment.name = cleanName
            payment.amountCents = cents
            payment.category = category
            payment.amountKind = kind
            let dateChanged = !Calendar.current.isDate(nextDueDate, inSameDayAs: payment.nextDueDate())
            if kind != .unknown, wasWaiting || dateChanged || frequency != payment.frequency {
                runner.reschedule(payment, nextDueDate: nextDueDate, frequency: frequency)
            }
        }
        // Anything due today (or earlier) is added straight away.
        _ = try? runner.addDuePayments()
        dismiss()
    }

    private func delete() {
        guard case .edit(let payment) = mode else { return }
        context.delete(payment)
        try? context.save()
        dismiss()
    }
}
