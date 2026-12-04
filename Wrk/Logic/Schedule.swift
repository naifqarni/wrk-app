import Foundation

struct ScheduledDay: Hashable, Identifiable, Sendable {
    var id: UUID
    var name: String
    /// 1 = Sunday … 7 = Saturday.
    var weekday: Int
}

/// Which workout is today, what's next, and what was missed. Pure, unit tested.
enum Schedule {
    static func weekdayName(_ weekday: Int) -> String {
        guard (1...7).contains(weekday) else { return "Any day" }
        let symbols = Calendar(identifier: .gregorian).weekdaySymbols
        return symbols[(max(1, min(7, weekday)) - 1)]
    }

    static func today(_ days: [ScheduledDay], now: Date, calendar cal: Calendar = Streak.calendar()) -> ScheduledDay? {
        let wd = cal.component(.weekday, from: now)
        return days.first { $0.weekday == wd }
    }

    /// The next scheduled workout strictly after today, with its date.
    static func next(_ days: [ScheduledDay], after now: Date, calendar cal: Calendar = Streak.calendar()) -> (day: ScheduledDay, date: Date)? {
        guard !days.isEmpty else { return nil }
        let start = cal.startOfDay(for: now)
        for offset in 1...7 {
            guard let date = cal.date(byAdding: .day, value: offset, to: start) else { continue }
            let wd = cal.component(.weekday, from: date)
            if let day = days.first(where: { $0.weekday == wd }) { return (day, date) }
        }
        return nil
    }

    /// Workouts scheduled earlier this week (Sunday onward) that have no session on or after their day.
    static func missed(_ days: [ScheduledDay], sessions: [(dayID: UUID?, date: Date)], now: Date,
                       calendar cal: Calendar = Streak.calendar()) -> [ScheduledDay] {
        let today = cal.startOfDay(for: now)
        let weekStart = Streak.weekStart(now, calendar: cal)
        var result: [ScheduledDay] = []
        for day in days.sorted(by: { $0.weekday < $1.weekday }) where (1...7).contains(day.weekday) {
            guard let date = cal.date(byAdding: .day, value: day.weekday - 1, to: weekStart), date < today else { continue }
            let done = sessions.contains { $0.dayID == day.id && $0.date >= date }
            if !done { result.append(day) }
        }
        return result
    }
}

enum Format {
    static func kg(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")))
    }

    static func signedKg(_ value: Double) -> String {
        if abs(value) < Progression.epsilon { return "BW" }
        return (value > 0 ? "+" : "−") + kg(abs(value))
    }

    static func set(_ s: LoggedSet, bodyweight: Bool) -> String {
        bodyweight ? (abs(s.weight) < Progression.epsilon ? "\(s.reps) reps" : "\(signedKg(s.weight)) × \(s.reps)")
                   : "\(kg(s.weight)) × \(s.reps)"
    }

    static func duration(_ t: TimeInterval) -> String {
        let total = Int(t.rounded())
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static func minutes(_ t: TimeInterval) -> String {
        let m = Int((t / 60).rounded())
        return m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min"
    }

    /// Parses "62.5" or "62,5".
    static func parse(_ text: String) -> Double? {
        let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }
}
