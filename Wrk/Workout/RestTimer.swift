import ActivityKit
import Foundation
import Observation
import UserNotifications

/// The rest timer between sets. Drives the in-app ring, a local notification and the Lock Screen Live Activity.
@MainActor
@Observable
final class RestTimer {
    private(set) var startDate: Date?
    private(set) var endDate: Date?
    /// Increments when a rest finishes in the foreground (drives the haptic).
    private(set) var finishedCount = 0
    private(set) var exerciseName = ""
    private(set) var nextSet = ""

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var activity: Activity<RestActivityAttributes>?
    private static let notificationID = "wrk.rest"

    var isRunning: Bool { endDate != nil }

    var total: TimeInterval {
        guard let s = startDate, let e = endDate else { return 0 }
        return max(1, e.timeIntervalSince(s))
    }

    func remaining(at date: Date = .now) -> TimeInterval {
        guard let e = endDate else { return 0 }
        return max(0, e.timeIntervalSince(date))
    }

    func start(exercise: String, nextSet: String, duration: TimeInterval = Pref.restDuration) {
        let now = Date.now
        startDate = now
        endDate = now.addingTimeInterval(duration)
        exerciseName = exercise
        self.nextSet = nextSet
        scheduleCompletion()
        Task { await self.startActivity() }
    }

    /// Adds (or with a negative value removes) time from the running rest.
    func add(_ seconds: TimeInterval) {
        guard let e = endDate else { return }
        let newEnd = e.addingTimeInterval(seconds)
        if newEnd <= Date.now.addingTimeInterval(1) {
            skip()
            return
        }
        endDate = newEnd
        scheduleCompletion()
        Task { await self.updateActivity() }
    }

    func skip() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        clear()
    }

    /// Call when the app returns to the foreground: a rest that ended while away is closed quietly.
    func refresh() {
        if let e = endDate, e <= .now { clear() }
    }

    private func complete() {
        guard endDate != nil else { return }
        finishedCount += 1
        clear()
    }

    private func clear() {
        task?.cancel()
        task = nil
        startDate = nil
        endDate = nil
        Task { await self.endActivities() }
    }

    private func scheduleCompletion() {
        task?.cancel()
        let delay = remaining()
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.complete()
        }

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        guard delay >= 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Rest is over"
        content.body = nextSet.isEmpty ? exerciseName : "\(exerciseName) · \(nextSet)"
        content.sound = .default
        content.interruptionLevel = .active
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))
    }

    // MARK: Live Activity

    private var contentState: RestActivityAttributes.ContentState? {
        guard let s = startDate, let e = endDate else { return nil }
        return .init(startDate: s, endDate: e, nextSet: nextSet)
    }

    private func startActivity() async {
        await endActivities()
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let state = contentState, let end = endDate else { return }
        let content = ActivityContent(state: state, staleDate: end.addingTimeInterval(30))
        activity = try? Activity.request(
            attributes: RestActivityAttributes(exerciseName: exerciseName, accent: AccentChoice.current.rawValue),
            content: content,
            pushType: nil)
    }

    private func updateActivity() async {
        guard let activity, let state = contentState, let end = endDate else { return }
        await activity.update(ActivityContent(state: state, staleDate: end.addingTimeInterval(30)))
    }

    private func endActivities() async {
        activity = nil
        for running in Activity<RestActivityAttributes>.activities {
            await running.end(nil, dismissalPolicy: .immediate)
        }
    }
}
