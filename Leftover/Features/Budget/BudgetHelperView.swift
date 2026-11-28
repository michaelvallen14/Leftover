import SwiftUI

/// Settings › Weekly budget › Help me choose: the same suggestions as the
/// first-launch setup. Nothing changes until "Use … / week" is tapped.
struct BudgetHelperView: View {
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @Environment(\.dismiss) private var dismiss

    @State private var draftCents = AppSettings.weeklyBudgetCents

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.m) {
                Text("Enter what comes in and what rent and bills cost each month. Income and bills aren't saved.")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                BudgetSuggestionsView(weeklyCents: $draftCents)
                Text("Now \(MoneyFormatter.wholeDollars(cents: budgetCents)) a week")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .padding(Theme.Spacing.m)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button {
                budgetCents = draftCents
                dismiss()
            } label: {
                Text("Use \(MoneyFormatter.wholeDollars(cents: draftCents)) / week")
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.onMint)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .contentTransition(.numericText())
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(Theme.Colors.mint)
            .disabled(draftCents == budgetCents)
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.bottom, Theme.Spacing.s)
            .animation(Theme.Motion.standard, value: draftCents)
        }
        .appBackground()
        .navigationTitle("Help me choose")
        .navigationBarTitleDisplayMode(.inline)
    }
}
