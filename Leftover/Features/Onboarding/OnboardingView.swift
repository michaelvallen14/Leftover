import SwiftUI

/// The first-launch setup: welcome, weekly budget, automatic logging, and a
/// few personal touches. Shown once to new users, and again from
/// Settings › Run setup again. Every step can be changed later in Settings.
struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, budget, logging, personalise }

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

    @State private var step: Step = .welcome
    @State private var showingGuide = false
    @State private var showingWallpaper = false
    @State private var showingWidgetHelp = false


    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            Group {
                switch step {
                case .welcome: welcome
                case .budget: budget
                case .logging: logging
                case .personalise: personalise
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
            .id(step)

            pageDots
            primaryButton
            if step == .logging {
                Button("I'll do this later") { advance() }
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
        .sheet(isPresented: $showingGuide) {
            NavigationStack {
                ApplePaySetupGuideView()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { showingGuide = false } } }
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
            Text("Hi, I'm Sprout")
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

    private var logging: some View {
        VStack(spacing: Theme.Spacing.m) {
            stepLabel(2)
            title("Log spending automatically")
            Text("iOS doesn't let apps set this up themselves, so it's a one-time step in Shortcuts. About a minute each.")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            loggingCard(
                color: CategoryCatalog.builtInColor(.transport), symbol: "creditcard",
                title: "Apple Pay taps", detail: "Every tap logs itself", action: { showingGuide = true }
            )
            loggingCard(
                color: CategoryCatalog.builtInColor(.entertainment), symbol: "camera.viewfinder",
                title: "Bank transfers", detail: "Screenshot a transfer, done", action: { showingGuide = true }
            )
            loggingCard(
                color: CategoryCatalog.builtInColor(.other), symbol: "mic",
                title: "Siri", detail: "\u{201C}Log spending in Leftover\u{201D}. Ready already", action: nil
            )
            Spacer()
        }
    }

    private var personalise: some View {
        VStack(spacing: Theme.Spacing.m) {
            stepLabel(3)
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
        Text("STEP \(number) OF 3")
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

    private func loggingCard(color: UInt32, symbol: String, title: String, detail: String, action: (() -> Void)?) -> some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color(hex: color)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.Fonts.rowTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(detail)
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Spacing.s)
            if let action {
                Button(action: action) {
                    Text("Set up")
                        .font(Theme.Fonts.body.weight(.semibold))
                        .foregroundStyle(Theme.Colors.onMint)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.Colors.mint)
                    .accessibilityLabel("Set up \(title)")
            }
        }
        .padding(Theme.Spacing.m)
        .background(CardFill(cornerRadius: Theme.Radius.card))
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
        Button(action: advance) {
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
        default: "Continue"
        }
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
