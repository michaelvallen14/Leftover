import SwiftUI
import SwiftData

/// The app's root: five tabs using the system TabView, which becomes
/// Liquid Glass automatically on iOS 26.
struct ContentView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Query private var customCategories: [CustomCategory]

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house", value: AppRouter.Tab.home) {
                HomeView(onSeeAllOwed: { router.selectedTab = .owed })
            }
            Tab("Transactions", systemImage: "list.bullet", value: AppRouter.Tab.transactions) {
                TransactionListView()
            }
            Tab("History", systemImage: "chart.xyaxis.line", value: AppRouter.Tab.history) {
                HistoryView()
            }
            Tab("Owed", systemImage: "person.2", value: AppRouter.Tab.owed) {
                OwedView()
            }
            Tab("Settings", systemImage: "gearshape", value: AppRouter.Tab.settings) {
                SettingsView()
            }
        }
        .tint(Theme.Colors.mint)
        .environment(\.categoryCatalog, CategoryCatalog(customCategories))
        .sheet(item: $router.splitRequest) { request in
            SplitSheetLoader(transactionID: request.transactionID)
        }
        .sheet(item: $router.recapWeek) { request in
            WeeklyRecapView(weekStart: request.weekStart)
                .environment(\.categoryCatalog, CategoryCatalog(customCategories))
        }
        .sheet(isPresented: $router.isAddingTransaction) {
            TransactionFormView(mode: .add)
        }
        .fullScreenCover(isPresented: $router.isShowingOnboarding) {
            OnboardingView()
                .environment(\.categoryCatalog, CategoryCatalog(customCategories))
        }
        .onAppear(perform: showOnboardingIfNew)
        .onOpenURL { router.handle($0) }
        .task(id: scenePhase) {
            // Keep the widgets current whenever the app opens or goes away.
            defer { WidgetSnapshotWriter.refresh(context: context) }
            guard scenePhase == .active else { return }
            if AppSettings.store.bool(forKey: AppSettings.Key.hasCompletedOnboarding) {
                await RecapNotifications.askOnce()
            }
            _ = try? RecurringRunner(context: context).addDuePayments()
            WidgetSnapshotWriter.refresh(context: context)
            await refreshCategorySuggestions()
        }
    }

    /// New users see the setup once. Existing users (anything saved) don't.
    private func showOnboardingIfNew() {
        let completed = AppSettings.store.bool(forKey: AppSettings.Key.hasCompletedOnboarding)
        let count = (try? context.fetchCount(FetchDescriptor<Transaction>())) ?? 0
        if OnboardingGate.shouldShow(completed: completed, transactionCount: count) {
            router.isShowingOnboarding = true
        } else if !completed {
            AppSettings.store.set(true, forKey: AppSettings.Key.hasCompletedOnboarding)
        }
    }

    /// Each time the app opens: rules first, then Claude API suggestions for
    /// merchants with no rule. Fails quietly (offline, no API key); you can
    /// always pick a category yourself.
    private func refreshCategorySuggestions() async {
        let suggester = Secrets.claudeAPIKey.map { ClaudeCategoryClient(apiKey: $0) }
        try? await CategorySuggestionRefresher(context: context, suggester: suggester).run()
    }
}

/// Finds the transaction a "Split it?" notification points to.
private struct SplitSheetLoader: View {
    let transactionID: UUID
    @Query private var matches: [Transaction]

    init(transactionID: UUID) {
        self.transactionID = transactionID
        _matches = Query(filter: #Predicate<Transaction> { $0.id == transactionID })
    }

    var body: some View {
        if let transaction = matches.first {
            SplitView(transaction: transaction)
        } else {
            Text("This transaction was deleted.")
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .appBackground()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppRouter())
        .modelContainer(try! SharedModelContainer.inMemory())
}
