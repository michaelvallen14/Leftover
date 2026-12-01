import SwiftUI

/// The first-launch setup: welcome, weekly budget, automatic logging, and a
/// few personal touches. Shown once to new users, and again from
/// Settings › Run setup again. Every step can be changed later in Settings.
struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, budget, regular, logging, personalise }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppSettings.Key.weeklyBudgetCents, store: AppSettings.store)
    private var budgetCents = AppSettings.defaultWeeklyBudgetCents
    @AppStorage(AppSettings.Key.splitRemindersEnabled, store: AppSettings.store)
    private var splitRemindersEnabled = false
    @AppStorage(AppSettings.Key.hasCompletedOnboarding, store: AppSettings.store)
    private var hasCompletedOnboarding = false
    @AppStorage(WallpaperSettings.Key.wallpaper, store: AppGroup.defaults)
    private var wallpaper: Wallpaper = .default
    @AppStorage(AppSettings.Key.paymentWays, store: AppSettings.store)
    private var paymentWaysText: String?
    @AppStorage(SetupGuide.applePay.doneKey, store: AppSettings.store) private var applePayDone = false
    @AppStorage(SetupGuide.transfers.doneKey, store: AppSettings.store) private var transfersDone = false
    @AppStorage(SetupGuide.receipts.doneKey, store: AppSettings.store) private var receiptsDone = false
    @AppStorage(SetupGuide.orders.doneKey, store: AppSettings.store) private var ordersDone = false

    @State private var step: Step = .welcome
    @State private var openGuide: SetupGuide?
    @State private var showingCatchUp = false
    @State private var showingWallpaper = false
    @State private var showingWidgetHelp = false


    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            backButton
            // Swipe left and right between pages, or use the buttons.
            TabView(selection: $step) {
                welcome.tag(Step.welcome)
                budget.tag(Step.budget)
                regular.tag(Step.regular)
                logging.tag(Step.logging)
                personalise.tag(Step.personalise)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            pageDots
            primaryButton
            if (step == .logging && nextGuide != nil) || step == .regular {
                Button(step == .regular ? "Skip, I'll add them later" : "I'll do this later") { advance() }
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.bottom, Theme.Spacing.m)
        .appBackground(.home, glides: true)
        .animation(reduceMotion ? .default : Theme.Motion.splash, value: step)
        .interactiveDismissDisabled()
        .sheet(isPresented: $showingCatchUp) {
            NavigationStack {
                WeekCatchUpView()
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { showingCatchUp = false } } }
            }
        }
        .sheet(item: $openGuide, onDismiss: openNextGuideIfDone) { guide in
            NavigationStack {
                SetupGuideView(guide: guide)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { openGuide = nil } } }
            }
        }
        .sheet(isPresented: $showingWallpaper) {
            NavigationStack {
                WallpaperSettingsView()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { showingWallpaper = false } } }
            }
        }
    }

    // MARK: - Steps

    private var welcome: some View {
        VStack(spacing: Theme.Spacing.m) {
            Spacer()
            AvatarView(mood: .chill, size: 190, animated: true)
            Text("Hi, I'm Lefty")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Leftover shows what's left to spend this week, and logs your spending for you. No bank login, and nothing leaves your phone.")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }

    /// Suggests a budget from income and bills (see BudgetSuggestionsView).
    private var budget: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.m) {
                stepLabel(1)
                title("Your weekly budget")
                Text("Tell me what comes in and what rent and bills cost, and I'll suggest a budget. It stays on your phone.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                BudgetSuggestionsView(weeklyCents: $budgetCents)
            }
            .padding(.bottom, Theme.Spacing.m)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// Subscriptions, rent and bills: added now so they log themselves.
    private var regular: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.m) {
                stepLabel(2)
                title("What do you pay regularly?")
                Text("Tap what you have. Not sure of the amount? Add it anyway and fill it in later.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                RegularPaymentsStep()
            }
            .padding(.bottom, Theme.Spacing.m)
        }
        .scrollIndicators(.hidden)
    }

    /// "How do you usually pay?": pick ways, and only their setups are shown.
    private var logging: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.m) {
                stepLabel(3)
                title("How do you usually pay?")
                Text("Pick all that fit. Leftover only sets up what you need.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(PaymentWay.allCases) { way in
                        PaymentWayTile(way: way, isOn: paymentWays.contains(way)) { toggle(way) }
                    }
                }
                planCard
                // Started mid-week? Offer to add what was spent since Monday.
                if WeekCatchUp.isWorthOffering(now: .now) {
                    Button { showingCatchUp = true } label: {
                        Label("Already spent since Monday? Catch up", systemImage: "arrow.counterclockwise")
                            .font(Theme.Fonts.body.weight(.semibold))
                            .foregroundStyle(Theme.Colors.mint)
                            .frame(minHeight: 44)
                    }
                }
            }
            .padding(.bottom, Theme.Spacing.m)
        }
        .scrollIndicators(.hidden)
    }

    /// "YOUR SETUP": one row per automation, ticked off as each is done.
    private var planCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text("YOUR SETUP")
                    .font(Theme.Fonts.sectionHeader)
                    .padding(.leading, Theme.Spacing.xs)
                    .tracking(0.9)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                Text(SetupPlan.summary(for: paymentWays))
                    .font(Theme.Fonts.rowDetail.weight(.semibold))
                    .foregroundStyle(Theme.Colors.mint)
            }
            if plan.isEmpty {
                Text("Nothing to set up. Log by hand, or say \u{201C}Log spending in Leftover\u{201D} to Siri.")
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(plan) { guide in
                    SetupGuideCard(guide: guide) { openGuide = guide }
                }
            }
        }
        .padding(.top, Theme.Spacing.s)
        .animation(Theme.Motion.standard, value: plan)
    }

    private var paymentWays: Set<PaymentWay> { SetupPlan.decode(paymentWaysText) }
    private var plan: [SetupGuide] { SetupPlan.guides(for: paymentWays) }
    private var nextGuide: SetupGuide? { SetupPlan.nextGuide(for: paymentWays, isDone: isDone) }

    private func toggle(_ way: PaymentWay) {
        var ways = paymentWays
        if ways.contains(way) { ways.remove(way) } else { ways.insert(way) }
        paymentWaysText = SetupPlan.encode(ways)
    }

    private func isDone(_ guide: SetupGuide) -> Bool {
        switch guide {
        case .applePay: applePayDone
        case .transfers: transfersDone
        case .receipts: receiptsDone
        case .orders: ordersDone
        }
    }

    /// Finishing one guide ("I've done this") opens the next straight away.
    private func openNextGuideIfDone() {
        guard step == .logging, let next = nextGuide, plan.contains(where: isDone) else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            openGuide = next
        }
    }

    private var personalise: some View {
        VStack(spacing: Theme.Spacing.m) {
            stepLabel(4)
            title("Make it yours")
            VStack(spacing: 0) {
                Toggle(isOn: reminderToggle) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\u{201C}Split it?\u{201D} reminders")
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text("After a big tap at food or fun")
                            .font(Theme.Fonts.rowDetail)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                .tint(Theme.Colors.mint)
                .padding(Theme.Spacing.m)
                Divider().padding(.leading, Theme.Spacing.m)
                linkRow("Wallpaper", value: wallpaper.displayName) { showingWallpaper = true }
                Divider().padding(.leading, Theme.Spacing.m)
                linkRow("Add the widget", value: showingWidgetHelp ? "Hide" : "How") {
                    withAnimation(Theme.Motion.standard) { showingWidgetHelp.toggle() }
                }
                if showingWidgetHelp {
                    Text("Touch and hold your Home Screen, tap Edit, then Add Widget, and search for Leftover. For a see-through look, choose Edit › Customize › Clear.")
                        .font(Theme.Fonts.secondary)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .padding([.horizontal, .bottom], Theme.Spacing.m)
                        .transition(.opacity)
                }
            }
            .background(CardFill(cornerRadius: Theme.Radius.card))
            Spacer()
            AvatarView(mood: .chill, size: 120, animated: true)
            Text("All set. Everything here is in Settings too.")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
            Spacer()
        }
    }

    // MARK: - Pieces

    private func stepLabel(_ number: Int) -> some View {
        Text("STEP \(number) OF 4")
            .font(Theme.Fonts.sectionHeader)
            .tracking(0.8)
            .foregroundStyle(Theme.Colors.textSecondary)
            .padding(.top, Theme.Spacing.xl)
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(.title.weight(.bold))
            .foregroundStyle(Theme.Colors.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func linkRow(_ title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text(value)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .padding(Theme.Spacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(Step.allCases, id: \.self) { dot in
                Capsule()
                    .fill(dot == step ? Theme.Colors.textPrimary : Theme.Colors.progressTrack)
                    .frame(width: dot == step ? 20 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(step.rawValue + 1) of \(Step.allCases.count)")
    }

    private var primaryButton: some View {
        Button {
            if step == .logging, let next = nextGuide { openGuide = next } else { advance() }
        } label: {
            Text(buttonTitle)
                .font(.headline)
                .foregroundStyle(Theme.Colors.onMint)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(Theme.Colors.mint)
    }

    private var buttonTitle: String {
        switch step {
        case .welcome: "Get started"
        case .personalise: "Go to Home"
        case .logging:
            if let next = nextGuide {
                plan.contains(where: isDone) ? "Next: \(next.title)" : "Start setup"
            } else {
                "Continue"
            }
        default: "Continue"
        }
    }

    /// Back to the previous page (you can also swipe).
    @ViewBuilder
    private var backButton: some View {
        HStack {
            if let previous = Step(rawValue: step.rawValue - 1) {
                Button {
                    step = previous
                } label: {
                    Label("Back", systemImage: "chevron.left")
                        .font(Theme.Fonts.body.weight(.medium))
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
            Spacer()
        }
        .frame(height: 44)
    }

    private func advance() {
        if let next = Step(rawValue: step.rawValue + 1) {
            step = next
        } else {
            hasCompletedOnboarding = true
            dismiss()
        }
    }

    /// Turning reminders on asks for notification permission, as in Settings.
    private var reminderToggle: Binding<Bool> {
        Binding(
            get: { splitRemindersEnabled },
            set: { isOn in
                guard isOn else { splitRemindersEnabled = false; return }
                Task { splitRemindersEnabled = await SplitNotifications.requestPermission() }
            }
        )
    }
}

/// A "How do you pay?" tile: tap to pick or unpick.
private struct PaymentWayTile: View {
    let way: PaymentWay
    let isOn: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                HStack {
                    Image(systemName: way.systemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(hex: way.guide.colorHex)))
                    Spacer()
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isOn ? Theme.Colors.mint : Theme.Colors.textSecondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(way.title)
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(way.detail)
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .padding(Theme.Spacing.m - 2)
            .background(CardFill(cornerRadius: Theme.Radius.card))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .strokeBorder(isOn ? Theme.Colors.mint.opacity(0.8) : .clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(Theme.Motion.standard, value: isOn)
        .accessibilityLabel("\(way.title). \(way.detail)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A setup card on the logging page: "Set up" until done, then a tick.
private struct SetupGuideCard: View {
    let guide: SetupGuide
    let onOpen: () -> Void
    @AppStorage private var isDone: Bool

    init(guide: SetupGuide, onOpen: @escaping () -> Void) {
        self.guide = guide
        self.onOpen = onOpen
        _isDone = AppStorage(wrappedValue: false, guide.doneKey, store: AppSettings.store)
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Theme.Spacing.m - 4) {
                Image(systemName: guide.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color(hex: guide.colorHex)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(guide.title)
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(guide.summary)
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Spacing.s)
                if isDone {
                    Label("Done", systemImage: "checkmark.circle.fill")
                        .labelStyle(.titleAndIcon)
                        .font(Theme.Fonts.body.weight(.semibold))
                        .foregroundStyle(Theme.Colors.mint)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    Text("Set up")
                        .font(Theme.Fonts.body.weight(.semibold))
                        .foregroundStyle(Theme.Colors.onMint)
                        .padding(.horizontal, Theme.Spacing.m - 2)
                        .padding(.vertical, Theme.Spacing.s)
                        .background(Capsule().fill(Theme.Colors.mint))
                }
            }
            .padding(Theme.Spacing.m)
            .background(CardFill(cornerRadius: Theme.Radius.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(Theme.Motion.standard, value: isDone)
        .accessibilityLabel("\(guide.title). \(isDone ? "Done" : "Set up")")
    }
}
