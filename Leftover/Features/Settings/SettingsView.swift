import SwiftUI
import SwiftData

struct SettingsView: View {
    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @AppStorage(AppSettings.Key.splitRemindersEnabled, store: AppSettings.store)
    private var splitRemindersEnabled = false
    @AppStorage(AppSettings.Key.splitThresholdCents, store: AppSettings.store)
    private var splitThresholdCents = AppSettings.defaultSplitThresholdCents
    @AppStorage(AppSettings.Key.weeklyRecapEnabled, store: AppSettings.store)
    private var weeklyRecapEnabled = true

    @AppStorage(WallpaperSettings.Key.wallpaper, store: AppGroup.defaults)
    private var wallpaper: Wallpaper = .default

    @Environment(\.modelContext) private var context
    @Query private var recurringPayments: [RecurringPayment]
    @Query private var customCategories: [CustomCategory]

    @State private var budgetText = ""
    @State private var thresholdText = ""
    @State private var permissionDenied = false
    @FocusState private var focusedField: Field?

    private enum Field { case budget, threshold }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    amountRow("Weekly budget", text: $budgetText, field: .budget)
                    NavigationLink {
                        BudgetHelperView()
                    } label: {
                        Text("Help me choose")
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    NavigationLink {
                        RecurringListView()
                    } label: {
                        HStack {
                            Text("Recurring")
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Spacer()
                            Text(recurringSummary)
                                .font(Theme.Fonts.body.monospacedDigit())
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    NavigationLink {
                        CategoriesView()
                    } label: {
                        HStack {
                            Text("Categories")
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Spacer()
                            Text(customCategories.isEmpty ? "" : "\(customCategories.count) of your own")
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                } header: {
                    sectionHeader("Budget")
                } footer: {
                    Text("Monday to Sunday. Rent & Bills don't count toward it.")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    ForEach(SetupGuide.allCases) { guide in
                        NavigationLink {
                            SetupGuideView(guide: guide)
                        } label: {
                            SetupGuideRow(guide: guide)
                        }
                    }
                    NavigationLink {
                        WeekCatchUpView()
                    } label: {
                        Text("Catch up on this week")
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    Button("Run setup again") { AppRouter.shared.isShowingOnboarding = true }
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Toggle("“Split it?” reminder", isOn: reminderToggle)
                        .tint(Theme.Colors.mint)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    if splitRemindersEnabled {
                        amountRow("For taps over", text: $thresholdText, field: .threshold)
                            .transition(.opacity)
                    }
                    Toggle("Sunday recap", isOn: recapToggle)
                        .tint(Theme.Colors.mint)
                        .foregroundStyle(Theme.Colors.textPrimary)
                } header: {
                    sectionHeader("Logging")
                } footer: {
                    Text(permissionDenied
                         ? "Notifications are off for Leftover. Turn them on in the iOS Settings app."
                         : "The reminder comes after a big Apple Pay tap at food, entertainment or somewhere new. The recap arrives Sundays at 8 pm.")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    NavigationLink {
                        WallpaperSettingsView()
                    } label: {
                        HStack {
                            Text("Wallpaper")
                                .foregroundStyle(Theme.Colors.textPrimary)
                            Spacer()
                            Text(wallpaper.displayName)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    NavigationLink {
                        AppIconSettingsView()
                    } label: {
                        Text("App icon")
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                } header: {
                    sectionHeader("Appearance")
                }
                .listRowBackground(GroupedRowFill())
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .appBackground(.settings, glides: true)
            .navigationTitle("Settings")
            .animation(Theme.Motion.standard, value: splitRemindersEnabled)
            .animation(Theme.Motion.standard, value: permissionDenied)
            .onAppear(perform: refreshFields)
            .onChange(of: budgetText) { save(budgetText, into: $budgetCents) }
            .onChange(of: thresholdText) { save(thresholdText, into: $splitThresholdCents) }
            .onChange(of: focusedField) { if focusedField == nil { refreshFields() } }
            .onChange(of: budgetCents) { if focusedField == nil { refreshFields() } }
        }
    }

    /// Small capitals above each group, as on the Transactions list.
    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Theme.Fonts.sectionHeader)
            .tracking(0.8)
            .foregroundStyle(Theme.Colors.textSecondary)
    }

    /// "4 · $1,883/mo", or empty when there are none.
    private var recurringSummary: String {
        guard !recurringPayments.isEmpty else { return "" }
        let monthly = recurringPayments.reduce(0) {
            $0 + RecurringSchedule.monthlyCents(amountCents: $1.amountCents, frequency: $1.frequency)
        }
        return "\(recurringPayments.count) · \(MoneyFormatter.wholeDollars(cents: monthly))/mo"
    }

    private func amountRow(_ title: String, text: Binding<String>, field: Field) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
            TextField("0", text: text)
                .amountInput(text)
                .multilineTextAlignment(.trailing)
                .font(Theme.Fonts.rowAmount)
                .foregroundStyle(Theme.Colors.textPrimary)
                .focused($focusedField, equals: field)
                .accessibilityLabel(title)
        }
    }

    /// Turning the reminder on is the only place Leftover asks for
    /// notification permission.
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
