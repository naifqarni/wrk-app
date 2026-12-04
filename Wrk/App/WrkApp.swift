import SwiftData
import SwiftUI
import UserNotifications

@main
struct WrkApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var workout = WorkoutController()
    let container: ModelContainer

    init() {
        Pref.registerDefaults()
        let demo = ProcessInfo.processInfo.arguments.contains("-demoData")
        let config = ModelConfiguration(isStoredInMemoryOnly: demo)
        do {
            container = try ModelContainer(for: Schema(WrkSchema.models), configurations: config)
        } catch {
            fatalError("Could not open the database: \(error)")
        }
        let context = container.mainContext
        if demo {
            Seed.insertDemoData(context)
        } else {
            Seed.seedIfNeeded(context)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(workout)
        }
        .modelContainer(container)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Show the rest-over banner even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
