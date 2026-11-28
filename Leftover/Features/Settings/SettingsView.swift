import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents

    @State private var budgetText = ""
    @FocusState private var editingBudget: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Weekly budget")
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Spacer()
                        TextField(
                            MoneyFormatter.compactEditableString(cents: AppSettings.defaultWeeklyBudgetCents),
                            text: $budgetText
                        )
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(Theme.Fonts.rowAmount)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .focused($editingBudget)
                        .accessibilityLabel("Weekly budget")
                    }
                } footer: {
                    Text("Monday to Sunday. Rent & Bills don't count toward it.")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .appBackground()
            .navigationTitle("Settings")
            .onAppear { budgetText = MoneyFormatter.compactEditableString(cents: budgetCents) }
            .onChange(of: budgetText) { saveBudget() }
            .onChange(of: editingBudget) {
                // Tidy the field when leaving it (e.g. "850.5" -> "850.50").
                if !editingBudget { budgetText = MoneyFormatter.compactEditableString(cents: budgetCents) }
            }
        }
    }

    private func saveBudget() {
        guard let cents = AmountParser.cents(from: budgetText), cents > 0 else { return }
        budgetCents = cents
    }
}
