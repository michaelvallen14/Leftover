import SwiftUI
import SwiftData
import UserNotifications

/// Settings. Every row says what it does in a line under its name, each
/// section opens with what it's for, and a "Make Leftover hands-free"
/// checklist sits on top until the three one-time setups are done.
struct SettingsView: View {
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @AppStorage(AppSettings.Key.splitRemindersEnabled, store: AppSettings.store)
    private var splitRemindersEnabled = false
    @AppStorage(AppSettings.Key.splitThresholdCents, store: AppSettings.store)
    private var splitThresholdCents = AppSettings.defaultSplitThresholdCents
    @AppStorage(AppSettings.Key.weeklyRecapEnabled, store: AppSettings.store)
    private var weeklyRecapEnabled = true
    @AppStorage(SetupGuide.applePay.doneKey, store: AppSettings.store) private var applePayDone = false
    @AppStorage(SetupGuide.transfers.doneKey, store: AppSettings.store) private var transfersDone = false
    @AppStorage(SetupGuide.receipts.doneKey, store: AppSettings.store) private var receiptsDone = false
    @AppStorage(SetupGuide.orders.doneKey, store: AppSettings.store) private var ordersDone = false
    @AppStorage(AppSettings.Key.claudeReadingAllowed, store: AppSettings.store) private var claudeReadingAllowed = false

    @AppStorage(WallpaperSettings.Key.wallpaper, store: AppGroup.defaults)
    private var wallpaper: Wallpaper = .default

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var recurringPayments: [RecurringPayment]
    @Query private var customCategories: [CustomCategory]

    @State private var budgetText = ""
    @State private var thresholdText = ""
    @State private var permissionDenied = false
    @State private var notificationsAllowed = false
    @State private var path: [SetupGuide] = []
    @FocusState private var focusedField: Field?

    private enum Field { case budget, threshold }

    private func isDone(_ guide: SetupGuide) -> Bool {
        switch guide {
        case .applePay: applePayDone
        case .transfers: transfersDone
        case .receipts: receiptsDone
        case .orders: ordersDone
        }
    }

    private var checklist: SetupChecklist.Status {
        SetupChecklist.Status(applePayDone: applePayDone, transfersDone: transfersDone,
                              recapOn: weeklyRecapEnabled && notificationsAllowed)
    }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                if !checklist.isComplete {
                    Section { checklistCard }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                        .transition(.opacity)
                }

                Section {
                    SettingsRow(icon: "wallet.bifold", color: 0x1E7A4C, title: "Weekly budget",
                                detail: "What you can spend, Monday to Sunday") {
                        DollarField(text: $budgetText, label: "Weekly budget")
                            .focused($focusedField, equals: .budget)
                    }
                    NavigationLink { BudgetHelperView() } label: {
                        SettingsRow(icon: "sparkles", color: 0x6B44C9, title: "Help me choose",
                                    detail: "Suggests a budget from your income")
                    }
                    NavigationLink { RecurringListView() } label: {
                        SettingsRow(icon: "repeat", color: 0x86652A, title: "Recurring",
                                    detail: "Subscriptions, rent and bills, logged on the day",
                                    value: recurringSummary)
                    }
                    NavigationLink { CategoriesView() } label: {
                        SettingsRow(icon: "tag", color: 0xC2501C, title: "Categories",
                                    detail: "The 9 built in, plus your own",
                                    value: customCategories.isEmpty ? "" : "\(customCategories.count) of yours")
                    }
                } header: {
                    sectionHeader("Your budget", blurb: "What Leftover counts down from each week.")
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    ForEach(SetupGuide.allCases) { guide in
                        NavigationLink(value: guide) {
                            SettingsRow(icon: guide.systemImage, color: guide.settingsColor,
                                        title: guide.title, detail: guide.settingsDetail) {
                                StatusPill(done: isDone(guide))
                            }
                        }
                    }
                    NavigationLink { WeekCatchUpView() } label: {
                        SettingsRow(icon: "calendar.badge.clock", color: 0x4553B5, title: "Catch up on this week",
                                    detail: "Add earlier payments from bank screenshots")
                    }
                    if TextReaders.onDeviceAvailable {
                        SettingsRow(icon: "apple.intelligence", color: 0x4F6BF2, title: "Reads on your iPhone",
                                    detail: "Apple Intelligence reads receipt emails and tricky screenshots") {
                            EmptyView()
                        }
                        SettingsRow(icon: "text.viewfinder", color: 0xB4683A, title: "Claude as backup",
                                    detail: "Only if your iPhone can't read one") {
                            Toggle("Claude as backup", isOn: $claudeReadingAllowed)
                                .labelsHidden()
                                .tint(Theme.Colors.mint)
                        }
                    } else {
                        SettingsRow(icon: "text.viewfinder", color: 0xB4683A, title: "Read with Claude",
                                    detail: "Needed for receipt emails and screenshots your phone can't read") {
                            Toggle("Read with Claude", isOn: $claudeReadingAllowed)
                                .labelsHidden()
                                .tint(Theme.Colors.mint)
                        }
                    }
                } header: {
                    sectionHeader("Automatic logging", blurb: "Set these up once and spending logs itself.")
                } footer: {
                    Text(TextReaders.onDeviceAvailable
                         ? "Receipt emails and tricky screenshots are read on your iPhone by Apple Intelligence. Nothing leaves your phone unless Claude as backup is on; then only the text of one it couldn't read is sent to Anthropic."
                         : "When on, the text of receipt emails and of transfer screenshots your phone can't read is sent to Anthropic's Claude to pick out the shop, amount and date. Other emails, your photos and the rest of your data never leave your phone.")
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    SettingsRow(icon: "bell.badge", color: 0xC0384A, title: "Sunday recap",
                                detail: "Your week wrapped up, Sundays at 8 pm") {
                        Toggle("Sunday recap", isOn: recapToggle)
                            .labelsHidden()
                            .tint(Theme.Colors.mint)
                    }
                    SettingsRow(icon: "person.2", color: 0x0F8F72, title: "“Split it?” reminder",
                                detail: "After a big tap at food, fun or somewhere new") {
                        Toggle("“Split it?” reminder", isOn: reminderToggle)
                            .labelsHidden()
                            .tint(Theme.Colors.mint)
                    }
                    if splitRemindersEnabled {
                        SettingsRow(icon: "dollarsign", color: 0x0F8F72, title: "For taps over",
                                    detail: "Smaller taps never ask") {
                            DollarField(text: $thresholdText, label: "Remind for taps over")
                                .focused($focusedField, equals: .threshold)
                        }
                        .transition(.opacity)
                    }
                } header: {
                    sectionHeader("Notifications", blurb: "Only these two. Leftover never nags.")
                } footer: {
                    if permissionDenied {
                        Text("Notifications are off for Leftover. Turn them on in the iOS Settings app.")
                            .foregroundStyle(Theme.Colors.coral)
                    }
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    NavigationLink { WallpaperSettingsView() } label: {
                        SettingsRow(icon: "photo", color: 0x4A5B68, title: "Wallpaper",
                                    detail: "Behind every screen", value: wallpaper.displayName)
                    }
                    NavigationLink { AppIconSettingsView() } label: {
                        SettingsRow(icon: "app.badge", color: 0x4F6BF2, title: "App icon",
                                    detail: "Lefty's face on your Home Screen",
                                    value: AppIconChoice(alternateIconName: UIApplication.shared.alternateIconName).displayName)
                    }
                } header: {
                    sectionHeader("Look & feel", blurb: "None of this changes how your money is counted.")
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    Button { AppRouter.shared.isShowingOnboarding = true } label: {
                        SettingsRow(icon: "arrow.counterclockwise", color: 0x5F6B73, title: "Run setup again",
                                    detail: "Walk through the first-time setup")
                    }
                } header: {
                    sectionHeader("Help", blurb: nil)
                } footer: {
                    VStack(spacing: Theme.Spacing.s) {
                        AvatarView(mood: .chill, size: 36)
                            .accessibilityHidden(true)
                        Text("Leftover · made with Lefty")
                            .font(.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, Theme.Spacing.l)
                }
                .listRowBackground(GroupedRowFill())
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .appBackground(.settings, glides: true)
            .navigationTitle("Settings")
            .navigationDestination(for: SetupGuide.self) { SetupGuideView(guide: $0) }
            .animation(Theme.Motion.standard, value: splitRemindersEnabled)
            .animation(Theme.Motion.standard, value: permissionDenied)
            .animation(Theme.Motion.standard, value: checklist)
            .onAppear(perform: refreshFields)
            .task(id: scenePhase) { await refreshPermission() }
            .onChange(of: budgetText) { save(budgetText, into: $budgetCents) }
            .onChange(of: thresholdText) { save(thresholdText, into: $splitThresholdCents) }
            .onChange(of: focusedField) { if focusedField == nil { refreshFields() } }
            .onChange(of: budgetCents) { if focusedField == nil { refreshFields() } }
        }
    }

    // MARK: - Checklist

    /// "Make Leftover hands-free": what's still to set up, one tap away.
    private var checklistCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m - 4) {
            HStack(spacing: Theme.Spacing.m - 4) {
                AvatarView(mood: .chill, size: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Make Leftover hands-free")
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(checklist.summary)
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            ForEach(SetupChecklist.Item.allCases) { item in
                let done = checklist.isDone(item)
                Button { open(item) } label: {
                    HStack(spacing: Theme.Spacing.m - 6) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(done ? Theme.Colors.mint : Theme.Colors.textSecondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(Theme.Fonts.body.weight(.medium))
                                .foregroundStyle(done ? Theme.Colors.textSecondary : Theme.Colors.textPrimary)
                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                        Spacer(minLength: 0)
                        if !done {
                            Text("Set up")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.Colors.mint)
                        }
                    }
                    .padding(.vertical, Theme.Spacing.s)
                    .padding(.horizontal, Theme.Spacing.m - 4)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.Colors.chipFill))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(done)
                .accessibilityLabel("\(item.title). \(done ? "Done" : "Not set up yet")")
            }
        }
        .padding(Theme.Spacing.m)
        .background(CardFill(cornerRadius: Theme.Radius.card))
    }

    private func open(_ item: SetupChecklist.Item) {
        switch item {
        case .applePay: path.append(.applePay)
        case .transfers: path.append(.transfers)
        case .recap: recapToggle.wrappedValue = true
        }
    }

    private func refreshPermission() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsAllowed = status == .authorized || status == .provisional
    }

    /// Small capitals above each group, with a line saying what it's for.
    private func sectionHeader(_ title: String, blurb: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(Theme.Fonts.sectionHeader)
                .tracking(0.8)
                .foregroundStyle(Theme.Colors.textSecondary)
            if let blurb {
                Text(blurb)
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .textCase(nil)
            }
        }
    }

    /// "$1,883/mo", "2 to fill in", or empty when there are none.
    private var recurringSummary: String {
        guard !recurringPayments.isEmpty else { return "" }
        let waiting = recurringPayments.filter(\.needsDetails).count
        if waiting > 0 { return "\(waiting) to fill in" }
        let monthly = recurringPayments.reduce(0) {
            $0 + RecurringSchedule.monthlyCents(amountCents: $1.amountCents, frequency: $1.frequency)
        }
        return "\(MoneyFormatter.wholeDollars(cents: monthly))/mo"
    }

    /// Turning the reminder on asks for notification permission.
    private var reminderToggle: Binding<Bool> {
        Binding(
            get: { splitRemindersEnabled },
            set: { isOn in
                guard isOn else { splitRemindersEnabled = false; return }
                Task {
                    let granted = await SplitNotifications.requestPermission()
                    splitRemindersEnabled = granted
                    permissionDenied = !granted
                }
            }
        )
    }

    /// Turning the recap on asks for notification permission if needed;
    /// turning it off cancels the one waiting for Sunday.
    private var recapToggle: Binding<Bool> {
        Binding(
            get: { weeklyRecapEnabled },
            set: { isOn in
                weeklyRecapEnabled = isOn
                Task { @MainActor in
                    if isOn {
                        let granted = await SplitNotifications.requestPermission()
                        permissionDenied = !granted
                        notificationsAllowed = granted
                    }
                    WidgetSnapshotWriter.refresh(context: context)
                }
            }
        )
    }

    private func save(_ text: String, into cents: Binding<Int>) {
        guard let value = AmountParser.cents(from: text), value > 0 else { return }
        cents.wrappedValue = value
    }

    /// Tidies the fields when you leave them (e.g. "850.5" -> "850.50").
    private func refreshFields() {
        budgetText = MoneyFormatter.compactEditableString(cents: budgetCents)
        thresholdText = MoneyFormatter.compactEditableString(cents: splitThresholdCents)
    }
}

/// A settings row: a coloured icon tile, the name, a line saying what it
/// does, and a value or control on the right.
struct SettingsRow<Trailing: View>: View {
    let icon: String
    let color: UInt32
    let title: String
    let detail: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color(hex: color)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(detail)
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Spacing.s)
            trailing
        }
        .padding(.vertical, 2)
    }
}

extension SettingsRow where Trailing == SettingsValue {
    init(icon: String, color: UInt32, title: String, detail: String, value: String = "") {
        self.init(icon: icon, color: color, title: title, detail: detail) { SettingsValue(text: value) }
    }
}

/// The grey value on the right of a row ("Leftover mint", "$1,820/mo").
struct SettingsValue: View {
    let text: String
    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
        }
    }
}

/// "Done" in mint, or "Set up" as a small sand pill.
struct StatusPill: View {
    let done: Bool
    var body: some View {
        if done {
            Label("Done", systemImage: "checkmark.circle.fill")
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.Colors.mint)
        } else {
            Text("Set up")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.Colors.onMint)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Theme.Colors.sand))
        }
    }
}

/// "$850": the dollar sign sits right against the number, which grows to
/// fit what's typed.
struct DollarField: View {
    @Binding var text: String
    let label: String

    var body: some View {
        HStack(spacing: 1) {
            Text("$")
                .foregroundStyle(Theme.Colors.textSecondary)
                .accessibilityHidden(true)
            TextField("0", text: $text)
                .amountInput($text)
                .fixedSize()
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityLabel(label)
        }
        .font(Theme.Fonts.rowAmount)
    }
}
