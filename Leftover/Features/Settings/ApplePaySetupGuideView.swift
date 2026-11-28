import SwiftUI

/// One static screen with the steps to connect Apple Pay and bank
/// screenshots to Leftover. Not an onboarding flow: it's only opened from
/// Settings. Leftover can't read bank app notifications, so they aren't needed.
struct ApplePaySetupGuideView: View {
    private struct Step: Identifiable {
        let id: Int
        let title: String
        let detail: String
    }

    private let steps = [
        Step(id: 1, title: "Add your bank card to Apple Wallet",
             detail: "Open Wallet, tap +, and add your CommBank or Revolut card."),
        Step(id: 2, title: "Turn on transaction notifications",
             detail: "In Wallet, tap the card, tap ••• then Card Details, and turn on Transaction Notifications."),
        Step(id: 3, title: "Let Wallet use mobile data",
             detail: "In the Settings app, open Mobile Service (Mobile Data on some iPhones), scroll down and turn on Wallet."),
        Step(id: 4, title: "Log each Apple Pay tap",
             detail: "In Shortcuts, open Automation and tap +. Choose Transaction, pick your card, select Run Immediately, then Next. Tap New Blank Automation and add Log Transaction. Set Merchant to Shortcut Input → Merchant, and Amount to Shortcut Input → Amount."),
        Step(id: 5, title: "Scan transfer screenshots",
             detail: "Create another automation: choose App, pick CommBank and Revolut, tick Is Closed, select Run Immediately, then Next. Add Get Latest Screenshots (set it to 10), then Scan Screenshots."),
    ]

    var body: some View {
        List {
            ForEach(steps) { step in
                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                    Text("\(step.id)")
                        .font(Theme.Fonts.rowAmount.weight(.semibold))
                        .foregroundStyle(Theme.Colors.mint)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(step.title)
                            .font(Theme.Fonts.body.weight(.semibold))
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text(step.detail)
                            .font(Theme.Fonts.secondary)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, Theme.Spacing.xs)
                .accessibilityElement(children: .combine)
                .listRowBackground(CardFill(cornerRadius: Theme.Radius.row))
            }

            Section {
            } footer: {
                Text("New taps and transfers appear under To review. Screenshots never leave your iPhone.")
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .appBackground()
        .navigationTitle("Apple Pay logging")
        .navigationBarTitleDisplayMode(.inline)
    }
}
