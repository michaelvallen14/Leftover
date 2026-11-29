import SwiftUI
import SwiftData

@main
struct LeftoverApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(WallpaperSettings.Key.wallpaper, store: AppGroup.defaults)
    private var wallpaper: Wallpaper = .default

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(AppRouter.shared)
                // A dark-only wallpaper switches the app to dark mode.
                .preferredColorScheme(wallpaper.forcesDark ? .dark : nil)
        }
        .modelContainer(SharedModelContainer.shared)
    }
}
