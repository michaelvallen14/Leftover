import SwiftUI
import SwiftData

/// The app's root: four tabs using the system TabView, which becomes
/// Liquid Glass automatically on iOS 26.
struct ContentView: View {
    enum AppTab: Hashable {
        case home, transactions, owed, settings
    }

    @State private var selectedTab: AppTab = .home
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                PlaceholderScreen(title: "Home", message: "Your week will show up here.")
            }
            Tab("Transactions", systemImage: "list.bullet", value: AppTab.transactions) {
                TransactionListView()
            }
            Tab("Owed", systemImage: "person.2", value: AppTab.owed) {
                PlaceholderScreen(title: "Owed", message: "Nobody owes you anything.")
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                PlaceholderScreen(title: "Settings", message: "Nothing to set yet.")
            }
        }
        .tint(Theme.Colors.mint)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await refreshCategorySuggestions()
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

#Preview {
    ContentView()
        .modelContainer(try! SharedModelContainer.inMemory())
}
