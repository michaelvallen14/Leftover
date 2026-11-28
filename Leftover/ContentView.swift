import SwiftUI
import SwiftData

/// The app's root: four tabs using the system TabView, which becomes
/// Liquid Glass automatically on iOS 26.
struct ContentView: View {
    enum AppTab: Hashable {
        case home, transactions, owed, settings
    }

    @State private var selectedTab: AppTab = .home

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
    }
}

#Preview {
    ContentView()
        .modelContainer(try! SharedModelContainer.inMemory())
}
