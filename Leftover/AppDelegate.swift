import UIKit
import UserNotifications

/// Sets up notification handling at launch, so tapping "Split it?" works even
/// when the app wasn't running. Does not ask for notification permission.
final class AppDelegate: NSObject, UIApplicationDelegate {
    private let notificationHandler = SplitNotificationHandler()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = notificationHandler
        SplitNotifications.registerCategory()
        return true
    }
}
