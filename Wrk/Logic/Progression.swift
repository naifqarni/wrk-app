import Foundation

/// One completed set, as plain values.
struct LoggedSet: Codable, Hashable, Sendable {
    var weight: Double
    var reps: Int
}

/// Everything one past session did for one exercise.
struct ExerciseHistoryEntry: Hashable, Sendable {
    var date: Date
    var sets: [LoggedSet]
    var plannedSets: Int
    var repMax: Int
    var toFailure: Bool
}

/// Double progression and record rules. Pure functions, unit tested in WrkTests.
enum Progression {
    static let epsilon = 0.001
    static let stallWindow: TimeInterval = 21 * 24 * 3600

    /// Heaviest set, ties broken by reps.
    static func topSet(_ sets: [LoggedSet]) -> LoggedSet? {
        sets.max { a, b in
            if abs(a.weight - b.weight) > epsilon { return a.weight < b.weight }
            return a.reps < b.reps
        }
    }

    /// True when `a` beats `b`: more weight, or the same weight for more reps.
    static func isBetter(_ a: LoggedSet, than b: LoggedSet) -> Bool {
        if a.weight > b.weight + epsilon { return true }
        return abs(a.weight - b.weight) <= epsilon && a.reps > b.reps
    }

    /// Double progression: every planned set reached the top of the rep range last time.
    static func shouldIncreaseWeight(last: ExerciseHistoryEntry?) -> Bool {
        guard let last, !last.toFailure, last.repMax > 0 else { return false }
        guard last.sets.count >= max(1, last.plannedSets) else { return false }
        return last.sets.allSatisfy { $0.reps >= last.repMax }
    }

    /// A set counts as progress when no earlier set had at least as much weight *and* at least as many reps.
    static func isImprovement(_ set: LoggedSet, over earlier: [LoggedSet]) -> Bool {
        !earlier.contains { $0.weight >= set.weight - epsilon && $0.reps >= set.reps }
    }

    /// Date of the last session where weight or reps went up (the first session counts).
    static func lastImprovement(in history: [ExerciseHistoryEntry]) -> Date? {
        var seen: [LoggedSet] = []
        var last: Date?
        for entry in history.sorted(by: { $0.date < $1.date }) where !entry.sets.isEmpty {
            if seen.isEmpty || entry.sets.contains(where: { isImprovement($0, over: seen) }) {
                last = entry.date
            }
            seen.append(contentsOf: entry.sets)
        }
        return last
    }

    /// Stalled: trained at least once since the last increase in weight or reps, and that increase is 3+ weeks old.
    static func isStalled(_ history: [ExerciseHistoryEntry], now: Date) -> Bool {
        let sorted = history.filter { !$0.sets.isEmpty }.sorted { $0.date < $1.date }
        guard let latest = sorted.last, let improved = lastImprovement(in: sorted) else { return false }
        return latest.date > improved && now.timeIntervalSince(improved) >= stallWindow
    }

    /// Personal record for the celebration: heavier than ever, or more reps than ever at the heaviest weight.
    static func isPersonalRecord(_ set: LoggedSet, history: [LoggedSet]) -> Bool {
        guard set.reps > 0, let best = topSet(history) else { return false }
        return isBetter(set, than: best)
    }

    /// Values to prefill set `index` with: the same set last time, else the last set last time.
    static func prefill(index: Int, last: ExerciseHistoryEntry?) -> LoggedSet? {
        guard let sets = last?.sets, !sets.isEmpty else { return nil }
        return index < sets.count ? sets[index] : sets.last
    }

    static func volume(_ sets: [LoggedSet]) -> Double {
        sets.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }
}

/// Weekly consistency: weeks in a row with at least `target` sessions. Weeks start on Sunday.
enum Streak {
    static func calendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 1
        cal.timeZone = .current
        return cal
    }

    static func weekStart(_ date: Date, calendar cal: Calendar) -> Date {
        cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
    }

    /// `streak` counts this week only once it reaches the target, so the number never drops mid-week.
    static func weekly(sessionDates: [Date], now: Date, target: Int = 3, calendar cal: Calendar = calendar()) -> (streak: Int, thisWeek: Int) {
        var counts: [Date: Int] = [:]
        for d in sessionDates { counts[weekStart(d, calendar: cal), default: 0] += 1 }
        let current = weekStart(now, calendar: cal)
        let thisWeek = counts[current] ?? 0
        var streak = thisWeek >= target ? 1 : 0
        var week = cal.date(byAdding: .weekOfYear, value: -1, to: current)!
        while (counts[week] ?? 0) >= target {
            streak += 1
            week = cal.date(byAdding: .weekOfYear, value: -1, to: week)!
        }
        return (streak, thisWeek)
    }
}
