import SwiftUI

/// The one-time Shortcuts setups, each with its own short steps.
nonisolated enum SetupGuide: String, CaseIterable, Identifiable, Sendable {
    case applePay, transfers, receipts, orders

    var id: String { rawValue }

    /// The two shown during first-time setup. The others live in Settings.
    static let core: [SetupGuide] = [.applePay, .transfers]

    struct Step: Identifiable, Sendable {
        let id: Int
        let systemImage: String
        let title: String
        let detail: String
    }

    var title: String {
        switch self {
        case .applePay: "Apple Pay taps"
        case .transfers: "Bank transfers"
        case .receipts: "Receipt emails"
        case .orders: "Food & shopping apps"
        }
    }

    /// The line under the title in Settings.
    var settingsDetail: String {
        switch self {
        case .applePay: "Every tap is added on its own"
        case .transfers: "Screenshot a transfer and it's added"
        case .receipts: "Online orders added from their receipt email"
        case .orders: "Reply with the amount after an order"
        }
    }

    /// The icon tile colour in Settings.
    var settingsColor: UInt32 {
        switch self {
        case .applePay: 0x2D69B0
        case .transfers: 0xB0397A
        case .receipts: 0x6B44C9
        case .orders: 0xC7742A
        }
    }

    var summary: String {
        switch self {
        case .applePay: "Every tap logs itself"
        case .transfers: "Screenshot a transfer, done"
        case .receipts: "Receipt emails log themselves"
        case .orders: "Reply with the amount, done"
        }
    }

    var systemImage: String {
        switch self {
        case .applePay: "creditcard"
        case .transfers: "camera.viewfinder"
        case .receipts: "envelope.badge"
        case .orders: "takeoutbag.and.cup.and.straw"
        }
    }

    var colorHex: UInt32 {
        switch self {
        case .applePay: CategoryCatalog.builtInColor(.transport)
        case .transfers: CategoryCatalog.builtInColor(.entertainment)
        case .receipts: CategoryCatalog.builtInColor(.entertainment)
        case .orders: CategoryCatalog.builtInColor(.foodAndDrink)
        }
    }

    /// Saved once the user taps "I've done this".
    var doneKey: String {
        switch self {
        case .applePay: "setupDoneApplePay"
        case .transfers: "setupDoneTransfers"
        case .receipts: "setupDoneReceipts"
        case .orders: "setupDoneOrders"
        }
    }

    /// Short on purpose: one action per step.
    var steps: [Step] {
        switch self {
        case .applePay:
            [
                Step(id: 1, systemImage: "wallet.pass", title: "Turn on card notifications",
                     detail: "Wallet → your card → ••• → Transaction Notifications"),
                Step(id: 2, systemImage: "antenna.radiowaves.left.and.right", title: "Let Wallet use mobile data",
                     detail: "Settings → Mobile Service → Wallet on"),
                Step(id: 3, systemImage: "plus.circle", title: "New automation",
                     detail: "Shortcuts → Automation → + → Wallet (called Transaction on some iOS versions)"),
                Step(id: 4, systemImage: "creditcard", title: "Pick your cards",
                     detail: "Leave every category and merchant ticked"),
                Step(id: 5, systemImage: "bolt.circle", title: "Run Immediately",
                     detail: "Not Run After Confirmation. Notify When Run can be off. Tap Next"),
                Step(id: 6, systemImage: "plus.rectangle.on.rectangle", title: "Start an empty shortcut",
                     detail: "Tap Create New Shortcut (or New Blank Automation, depending on your iOS)"),
                Step(id: 7, systemImage: "square.and.arrow.down", title: "Add Log Transaction",
                     detail: "Search Leftover, tap Log Transaction"),
                Step(id: 8, systemImage: "dollarsign.circle", title: "Fill in Amount",
                     detail: "Tap Amount → Shortcut Input. Tap it again → Amount"),
                Step(id: 9, systemImage: "storefront", title: "Fill in Merchant",
                     detail: "Tap Merchant → Shortcut Input. Tap it again → Merchant"),
                Step(id: 10, systemImage: "hand.thumbsup", title: "Tap Done",
                     detail: "Every tap now logs itself, no typing"),
            ]
        case .transfers:
            [
                Step(id: 1, systemImage: "plus.circle", title: "New automation",
                     detail: "Shortcuts → Automation → + → App"),
                Step(id: 2, systemImage: "building.columns", title: "Pick your bank apps",
                     detail: "Tick Is Closed, untick Is Opened, choose Run Immediately, then Next"),
                Step(id: 3, systemImage: "plus.rectangle.on.rectangle", title: "Start an empty shortcut",
                     detail: "Tap Create New Shortcut (or New Blank Automation, depending on your iOS)"),
                Step(id: 4, systemImage: "photo.on.rectangle", title: "Add Get Latest Screenshots",
                     detail: "Search it and add it. 6 to 10 screenshots is plenty"),
                Step(id: 5, systemImage: "doc.text.magnifyingglass", title: "Add Scan Screenshots",
                     detail: "Search Leftover, tap Scan Screenshots. It picks up the screenshots by itself"),
                Step(id: 6, systemImage: "hand.thumbsup", title: "Tap Done",
                     detail: "Screenshot a transfer, close your bank app, check To review"),
            ]
        case .receipts:
            [
                Step(id: 1, systemImage: "envelope", title: "Add your email to Mail",
                     detail: "Settings → Apps → Mail → Mail Accounts → Add Account. Use the one your receipts go to"),
                Step(id: 2, systemImage: "plus.circle", title: "New automation",
                     detail: "Shortcuts → Automation → + → Email"),
                Step(id: 3, systemImage: "tray", title: "Pick your account",
                     detail: "Tap Account and choose it. If it needs more, set Subject Contains to order, then repeat these steps for receipt and invoice"),
                Step(id: 4, systemImage: "bolt.circle", title: "Run Immediately",
                     detail: "Not Run After Confirmation. Notify When Run can be off. Tap Next"),
                Step(id: 5, systemImage: "plus.rectangle.on.rectangle", title: "Start an empty shortcut",
                     detail: "Tap Create New Shortcut (or New Blank Automation, depending on your iOS)"),
                Step(id: 6, systemImage: "envelope.open", title: "Add Log Receipt Email",
                     detail: "Search Leftover, tap Log Receipt Email"),
                Step(id: 7, systemImage: "text.cursor", title: "Fill in Email",
                     detail: "Tap Email → Shortcut Input. Then tap the arrow: Subject → Shortcut Input › Subject, Attachments → Shortcut Input › Attachments"),
                Step(id: 8, systemImage: "hand.thumbsup", title: "Tap Done",
                     detail: "iPhones with Apple Intelligence read receipts themselves. Others: turn on Settings › Read with Claude"),
                Step(id: 9, systemImage: "checkmark.shield", title: "That's it",
                     detail: "Receipts land in To review. Other emails are skipped on your phone and never sent anywhere"),
            ]
        case .orders:
            [
                Step(id: 1, systemImage: "bell.badge", title: "Allow notifications",
                     detail: "Settings → Notifications → Leftover → Allow Notifications"),
                Step(id: 2, systemImage: "plus.circle", title: "New automation",
                     detail: "Shortcuts → Automation → + → App"),
                Step(id: 3, systemImage: "takeoutbag.and.cup.and.straw", title: "Pick your apps",
                     detail: "HungryPanda, Uber Eats, DoorDash… Tick Is Closed, untick Is Opened, choose Run Immediately, then Next"),
                Step(id: 4, systemImage: "plus.rectangle.on.rectangle", title: "Start an empty shortcut",
                     detail: "Tap Create New Shortcut (or New Blank Automation, depending on your iOS)"),
                Step(id: 5, systemImage: "questionmark.bubble", title: "Add Ask About Order",
                     detail: "Search Leftover, tap Ask About Order"),
                Step(id: 6, systemImage: "character.cursor.ibeam", title: "Name the app (optional)",
                     detail: "Type HungryPanda. Picked several apps? Leave it empty and reply \u{201C}32.74 HungryPanda\u{201D}"),
                Step(id: 7, systemImage: "hand.thumbsup", title: "Tap Done",
                     detail: "After ordering, close the app, hold Leftover's notification and type the amount"),
            ]
        }
    }
}

/// One setup guide: numbered steps with an icon each, a button that opens
/// Shortcuts, and "I've done this", which ticks it off.
struct SetupGuideView: View {
    let guide: SetupGuide

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage private var isDone: Bool

    init(guide: SetupGuide) {
        self.guide = guide
        _isDone = AppStorage(wrappedValue: false, guide.doneKey, store: AppSettings.store)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.s + 4) {
                ForEach(guide.steps) { step in
                    HStack(spacing: Theme.Spacing.m - 4) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: step.systemImage)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Color(hex: guide.colorHex)))
                            Text("\(step.id)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Theme.Colors.onMint)
                                .frame(width: 18, height: 18)
                                .background(Circle().fill(Theme.Colors.mint))
                                .offset(x: 4, y: -4)
                        }
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(step.title)
                                .font(Theme.Fonts.rowTitle)
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Text(step.detail)
                                .font(Theme.Fonts.rowDetail)
                                .foregroundStyle(Theme.Colors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(Theme.Spacing.m - 4)
                    .background(CardFill(cornerRadius: Theme.Radius.card))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Step \(step.id): \(step.title). \(step.detail)")
                }

                Button {
                    if let url = URL(string: "shortcuts://") { openURL(url) }
                } label: {
                    Label("Open Shortcuts", systemImage: "arrow.up.forward.app")
                        .font(Theme.Fonts.body.weight(.semibold))
                        .foregroundStyle(Theme.Colors.mint)
                        .frame(minHeight: 44)
                }
                .padding(.top, Theme.Spacing.s)
            }
            .padding(Theme.Spacing.m)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                withAnimation(Theme.Motion.standard) { isDone.toggle() }
                if isDone { dismiss() }
            } label: {
                Label(isDone ? "Done. Tap to undo" : "I've done this", systemImage: isDone ? "checkmark.circle.fill" : "checkmark")
                    .font(.headline)
                    .foregroundStyle(Theme.Colors.onMint)
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(Theme.Colors.mint)
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.bottom, Theme.Spacing.s)
        }
        .appBackground()
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A row for a setup guide: its icon, name, and a tick once done.
struct SetupGuideRow: View {
    let guide: SetupGuide
    @AppStorage private var isDone: Bool

    init(guide: SetupGuide) {
        self.guide = guide
        _isDone = AppStorage(wrappedValue: false, guide.doneKey, store: AppSettings.store)
    }

    var body: some View {
        HStack {
            Text(guide.title)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
            if isDone {
                Label("Done", systemImage: "checkmark.circle.fill")
                    .labelStyle(.titleAndIcon)
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.mint)
            }
        }
    }
}
