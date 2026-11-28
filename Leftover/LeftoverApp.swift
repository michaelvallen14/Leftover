import SwiftUI
import SwiftData

@main
struct LeftoverApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(AppRouter.shared)
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
