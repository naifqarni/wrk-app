import Foundation
import UserNotifications

/// Local reminders: the evening before each workout day, and a weekly weigh-in.
enum Reminders {
    private static let prefix = "wrk.reminder."

    @discardableResult
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(days: [ScheduledDay]) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })

        let defaults = UserDefaults.standard
        if defaults.bool(forKey: Pref.nightReminder) {
            let minutes = defaults.integer(forKey: Pref.nightReminderMinutes)
            for day in days where (1...7).contains(day.weekday) {
                let eve = day.weekday == 1 ? 7 : day.weekday - 1
                let content = UNMutableNotificationContent()
                content.title = "Sleep early, workout tomorrow"
                content.body = "\(day.name) is tomorrow."
                content.sound = .default
                var comps = DateComponents()
                comps.weekday = eve
                comps.hour = minutes / 60
                comps.minute = minutes % 60
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                try? await center.add(UNNotificationRequest(identifier: "\(prefix)night.\(day.weekday)", content: content, trigger: trigger))
            }
        }
        if defaults.bool(forKey: Pref.weighInReminder) {
            let minutes = defaults.integer(forKey: Pref.weighInMinutes)
            let content = UNMutableNotificationContent()
            content.title = "Weekly weigh-in"
            content.body = "Step on the scale before breakfast and log it in wrk."
            content.sound = .default
            var comps = DateComponents()
            comps.weekday = defaults.integer(forKey: Pref.weighInWeekday)
            comps.hour = minutes / 60
            comps.minute = minutes % 60
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: "\(prefix)weighin", content: content, trigger: trigger))
        }
    }
}
