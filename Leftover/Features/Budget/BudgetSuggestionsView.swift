import SwiftUI

/// Asks for monthly take-home pay and rent & bills, then offers Saver,
/// Balanced and Relaxed weekly budgets with what each saves a month.
/// "Or set my own amount" switches to typing a number.
///
/// Used in the first-launch setup and in Settings › Weekly budget › Help me
/// choose. It only updates `weeklyCents`; the screen decides when to save.
/// Income and bills are never stored.
struct BudgetSuggestionsView: View {
    @Binding var weeklyCents: Int

    @State private var incomeText = ""
    @State private var billsText = ""
    @State private var budgetText = ""
    @State private var chosenStyle: BudgetPlanner.Option.Style?
    @State private var usingOwnAmount = false

    private enum Field { case income, bills, budget }
    @FocusState private var focusedField: Field?

    private let quickBudgets = [50_000, 85_000, 100_000]

    var body: some View {
        let options = BudgetPlanner.options(
            monthlyIncomeCents: AmountParser.cents(from: incomeText) ?? 0,
            monthlyBillsCents: AmountParser.cents(from: billsText) ?? 0
        )
        let hasIncome = (AmountParser.cents(from: incomeText) ?? 0) > 0

        VStack(spacing: Theme.Spacing.m) {
            VStack(spacing: 0) {
                moneyField("Take-home pay a month", text: $incomeText, field: .income)
                Divider().padding(.leading, Theme.Spacing.m)
                moneyField("Rent & bills a month", text: $billsText, field: .bills)
            }
            .background(CardFill(cornerRadius: Theme.Radius.card))

            if !options.isEmpty && !usingOwnAmount {
                VStack(spacing: Theme.Spacing.s) {
                    ForEach(options) { optionCard($0) }
                }
                .transition(.opacity)
            } else if hasIncome && options.isEmpty && !usingOwnAmount {
                Text("Rent and bills are more than your take-home pay, so there's nothing left to plan with. You can still set an amount yourself.")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if usingOwnAmount {
                ownAmount
                    .transition(.opacity)
            }

            // Switch between the suggestions and your own amount (no switch
            // back when there are no suggestions to show).
            if !(usingOwnAmount && options.isEmpty) {
                Button(usingOwnAmount ? "Show suggestions" : "Or set my own amount") {
                    withAnimation(Theme.Motion.standard) {
                        usingOwnAmount.toggle()
                        focusedField = nil
                    }
                }
                .font(Theme.Fonts.body.weight(.medium))
                .foregroundStyle(Theme.Colors.mint)
                .frame(minHeight: 44)
            }
        }
        .animation(Theme.Motion.standard, value: options)
        .animation(Theme.Motion.standard, value: weeklyCents)
        .onAppear { preselect(options) }
        .onChange(of: options) { preselect(options) }
    }

    /// Keeps the chosen style (Balanced at first) selected as the numbers
    /// change, and uses its budget.
    private func preselect(_ options: [BudgetPlanner.Option]) {
        guard !usingOwnAmount,
              let pick = options.first(where: { $0.style == (chosenStyle ?? .balanced) }) ?? options.first
        else { return }
        chosenStyle = pick.style
        weeklyCents = pick.weeklyBudgetCents
    }

    private func moneyField(_ label: String, text: Binding<String>, field: Field) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
            Text("$")
                .foregroundStyle(Theme.Colors.textSecondary)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(Theme.Fonts.rowAmount)
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: 110)
                .focused($focusedField, equals: field)
                .accessibilityLabel(label)
        }
        .padding(Theme.Spacing.m)
    }

    private func optionCard(_ option: BudgetPlanner.Option) -> some View {
        let selected = chosenStyle == option.style
        return Button {
            chosenStyle = option.style
            weeklyCents = option.weeklyBudgetCents
            focusedField = nil
        } label: {
            HStack(spacing: Theme.Spacing.m - 4) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.Colors.mint : Theme.Colors.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.style.name)
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text("Save about \(MoneyFormatter.wholeDollars(cents: option.monthlySavingsCents))/mo")
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .contentTransition(.numericText())
                        .accessibilityLabel("Saves about \(MoneyFormatter.wholeDollars(cents: option.monthlySavingsCents)) a month")
                }
                Spacer()
                Text("\(MoneyFormatter.wholeDollars(cents: option.weeklyBudgetCents)) / week")
                    .font(Theme.Fonts.rowAmountStrong)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .contentTransition(.numericText())
            }
            .padding(Theme.Spacing.m)
            .background {
                CardFill(cornerRadius: Theme.Radius.card)
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .strokeBorder(Theme.Colors.mint, lineWidth: selected ? 2 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The plain amount: type it or tap a quick pick.
    private var ownAmount: some View {
        VStack(spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("$")
                    .font(Theme.Fonts.amountEntry)
                    .foregroundStyle(Theme.Colors.textSecondary)
                TextField("850", text: $budgetText)
                    .font(Theme.Fonts.amountEntry)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .keyboardType(.decimalPad)
                    .fixedSize()
                    .focused($focusedField, equals: .budget)
                    .accessibilityLabel("Weekly budget in dollars")
                    .onChange(of: budgetText) {
                        if let cents = AmountParser.cents(from: budgetText), cents > 0 { weeklyCents = cents }
                    }
            }
            HStack(spacing: Theme.Spacing.s) {
                ForEach(quickBudgets, id: \.self) { cents in
                    Button {
                        weeklyCents = cents
                        budgetText = MoneyFormatter.compactEditableString(cents: cents)
                        focusedField = nil
                    } label: {
                        Text(MoneyFormatter.wholeDollars(cents: cents))
                            .font(Theme.Fonts.body.weight(.medium))
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .padding(.horizontal, Theme.Spacing.m)
                            .padding(.vertical, Theme.Spacing.s + 2)
                            .background {
                                CardFill(cornerRadius: Theme.Radius.capsule)
                                    .overlay(Capsule().strokeBorder(Theme.Colors.mint, lineWidth: weeklyCents == cents ? 2 : 0))
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(weeklyCents == cents ? .isSelected : [])
                }
            }
            Text("That's about \(MoneyFormatter.wholeDollars(cents: OnboardingGate.dailyCents(weeklyCents: weeklyCents))) a day.")
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .contentTransition(.numericText())
        }
        .onAppear { budgetText = MoneyFormatter.compactEditableString(cents: weeklyCents) }
    }
}
