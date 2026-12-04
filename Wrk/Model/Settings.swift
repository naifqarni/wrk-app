import Foundation

/// Keys for values kept in UserDefaults (read with @AppStorage in views).
enum Pref {
    static let restSeconds = "restSeconds"           // Int, default 120
    static let appearance = "appearance"             // "dark" | "system"
    static let proteinTarget = "proteinTarget"       // Int, default 125
    static let startWeight = "startWeight"           // Double, default 57
    static let goalWeight = "goalWeight"             // Double, default 61
    static let nightReminder = "nightReminder"       // Bool
    static let nightReminderMinutes = "nightReminderMinutes" // minutes after midnight, default 21:30
    static let weighInReminder = "weighInReminder"   // Bool
    static let weighInWeekday = "weighInWeekday"     // 1…7, default Friday (6)
    static let weighInMinutes = "weighInMinutes"     // default 08:00
    static let seeded = "seededProgram.v1"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            restSeconds: 120,
            appearance: "dark",
            proteinTarget: 125,
            startWeight: 57.0,
            goalWeight: 61.0,
            nightReminder: false,
            nightReminderMinutes: 21 * 60 + 30,
            weighInReminder: false,
            weighInWeekday: 6,
            weighInMinutes: 8 * 60,
        ])
    }

    static var restDuration: TimeInterval {
        TimeInterval(max(15, UserDefaults.standard.integer(forKey: restSeconds)))
    }
}
