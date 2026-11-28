import SwiftUI
import SwiftData

/// Add or edit a transaction. Built for speed: the amount field is focused
/// with the number pad on open, the date defaults to now, merchant is next.
struct TransactionFormView: View {
    enum Mode: Identifiable {
        case add
        case edit(Transaction)

        var id: String {
            switch self {
            case .add: "add"
            case .edit(let transaction): transaction.id.uuidString
            }
        }
    }

    private enum Field { case amount, merchant }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var merchant = ""
    @State private var date = Date.now
    @FocusState private var focusedField: Field?

    private var amountCents: Int? {
        guard let cents = AmountParser.cents(from: amountText), cents > 0 else { return nil }
        return cents
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("0.00", text: $amountText)
                        .font(Theme.Fonts.amountEntry)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .keyboardType(.decimalPad)
                        .focused($focusedField, equals: .amount)
                        .accessibilityLabel("Amount")
                }
                .listRowBackground(Color.clear)

                Section {
                    TextField("Merchant or person", text: $merchant)
                        .focused($focusedField, equals: .merchant)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .onSubmit(save)
                    DatePicker("Date", selection: $date)
                }
                .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
                .foregroundStyle(Theme.Colors.textPrimary)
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
                        .disabled(amountCents == nil)
                }
            }
            .onAppear(perform: prefill)
        }
    }

    private var title: String {
        switch mode {
        case .add: "Add"
        case .edit: "Edit"
        }
    }

    private func prefill() {
        switch mode {
        case .add:
            focusedField = .amount
        case .edit(let transaction):
            amountText = MoneyFormatter.editableString(cents: transaction.amountCents)
            merchant = transaction.merchant
            date = transaction.date
        }
    }

    private func save() {
        guard let amountCents else { return }
        let logger = TransactionLogger(context: context)
        switch mode {
        case .add:
            try? logger.addManual(merchant: merchant, amountCents: amountCents, date: date)
        case .edit(let transaction):
            try? logger.update(transaction, merchant: merchant, amountCents: amountCents, date: date)
        }
        dismiss()
    }
}
