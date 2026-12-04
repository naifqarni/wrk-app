import XCTest
@testable import Wrk

final class ProgressionTests: XCTestCase {
    private let day: TimeInterval = 86400
    private func entry(_ daysAgo: Double, _ sets: [(Double, Int)], planned: Int = 3, repMax: Int = 10, failure: Bool = false, now: Date) -> ExerciseHistoryEntry {
        ExerciseHistoryEntry(date: now.addingTimeInterval(-daysAgo * day),
                             sets: sets.map { LoggedSet(weight: $0.0, reps: $0.1) },
                             plannedSets: planned, repMax: repMax, toFailure: failure)
    }

    func testIncreaseWhenAllSetsHitTopOfRange() {
        let now = Date()
        XCTAssertTrue(Progression.shouldIncreaseWeight(last: entry(2, [(60, 10), (60, 10), (60, 10)], now: now)))
        XCTAssertFalse(Progression.shouldIncreaseWeight(last: entry(2, [(60, 10), (60, 10), (60, 9)], now: now)))
        // Only two of three planned sets done: no suggestion.
        XCTAssertFalse(Progression.shouldIncreaseWeight(last: entry(2, [(60, 10), (60, 10)], now: now)))
        // Max-reps exercises have no range.
        XCTAssertFalse(Progression.shouldIncreaseWeight(last: entry(2, [(0, 12), (0, 11), (0, 10)], failure: true, now: now)))
        XCTAssertFalse(Progression.shouldIncreaseWeight(last: nil))
    }

    func testStalledAfterThreeWeeksWithoutIncrease() {
        let now = Date()
        let history = [
            entry(28, [(40, 8), (40, 8), (40, 7)], now: now),
            entry(21, [(40, 8), (40, 8), (40, 7)], now: now),
            entry(14, [(40, 8), (40, 7), (40, 7)], now: now),
            entry(7, [(40, 8), (40, 8), (40, 7)], now: now),
        ]
        XCTAssertTrue(Progression.isStalled(history, now: now))
    }

    func testNotStalledWhenRepsWentUp() {
        let now = Date()
        let history = [
            entry(28, [(40, 8), (40, 8), (40, 7)], now: now),
            entry(14, [(40, 8), (40, 8), (40, 7)], now: now),
            entry(7, [(40, 9), (40, 8), (40, 7)], now: now),
        ]
        XCTAssertFalse(Progression.isStalled(history, now: now))
    }

    func testNotStalledWithShortHistory() {
        let now = Date()
        XCTAssertFalse(Progression.isStalled([entry(10, [(40, 8)], now: now), entry(3, [(40, 8)], now: now)], now: now))
        XCTAssertFalse(Progression.isStalled([], now: now))
    }

    func testAssistedPullUpsLessAssistIsProgress() {
        let now = Date()
        let history = [
            entry(30, [(-20, 8)], failure: true, now: now),
            entry(20, [(-20, 8)], failure: true, now: now),
            entry(5, [(-17.5, 8)], failure: true, now: now),
        ]
        XCTAssertFalse(Progression.isStalled(history, now: now))
    }

    func testPersonalRecord() {
        let past = [LoggedSet(weight: 60, reps: 8), LoggedSet(weight: 57.5, reps: 10)]
        XCTAssertTrue(Progression.isPersonalRecord(LoggedSet(weight: 62.5, reps: 6), history: past))
        XCTAssertTrue(Progression.isPersonalRecord(LoggedSet(weight: 60, reps: 9), history: past))
        XCTAssertFalse(Progression.isPersonalRecord(LoggedSet(weight: 60, reps: 8), history: past))
        XCTAssertFalse(Progression.isPersonalRecord(LoggedSet(weight: 57.5, reps: 11), history: past))
        XCTAssertFalse(Progression.isPersonalRecord(LoggedSet(weight: 100, reps: 5), history: []))
    }

    func testPrefill() {
        let now = Date()
        let last = entry(3, [(60, 10), (60, 9), (60, 8)], now: now)
        XCTAssertEqual(Progression.prefill(index: 1, last: last), LoggedSet(weight: 60, reps: 9))
        XCTAssertEqual(Progression.prefill(index: 4, last: last), LoggedSet(weight: 60, reps: 8))
        XCTAssertNil(Progression.prefill(index: 0, last: nil))
    }
}

final class ScheduleTests: XCTestCase {
    private let cal = Streak.calendar()
    private let upper1 = ScheduledDay(id: UUID(), name: "Upper 1", weekday: 1)
    private let lower = ScheduledDay(id: UUID(), name: "Lower", weekday: 3)
    private let upper2 = ScheduledDay(id: UUID(), name: "Upper 2", weekday: 5)
    private var days: [ScheduledDay] { [upper1, lower, upper2] }

    /// A date in a known week: Sunday 1 Nov 2026 + offset days, at noon.
    private func date(_ offset: Int) -> Date {
        let sunday = cal.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12))!
        return cal.date(byAdding: .day, value: offset, to: sunday)!
    }

    func testToday() {
        XCTAssertEqual(Schedule.today(days, now: date(0), calendar: cal)?.name, "Upper 1")
        XCTAssertEqual(Schedule.today(days, now: date(2), calendar: cal)?.name, "Lower")
        XCTAssertNil(Schedule.today(days, now: date(1), calendar: cal))
    }

    func testNextOnRestDay() {
        let next = Schedule.next(days, after: date(1), calendar: cal)
        XCTAssertEqual(next?.day.name, "Lower")
        let afterThursday = Schedule.next(days, after: date(4), calendar: cal)
        XCTAssertEqual(afterThursday?.day.name, "Upper 1")
    }

    func testMissed() {
        // Wednesday; Sunday done, Tuesday missed.
        let sessions: [(dayID: UUID?, date: Date)] = [(upper1.id, date(0))]
        let missed = Schedule.missed(days, sessions: sessions, now: date(3), calendar: cal)
        XCTAssertEqual(missed.map(\.name), ["Lower"])
        // Doing Lower on Wednesday clears it.
        let caughtUp = sessions + [(dayID: Optional(lower.id), date: date(3))]
        XCTAssertTrue(Schedule.missed(days, sessions: caughtUp, now: date(3), calendar: cal).isEmpty)
    }

    func testStreak() {
        // Three sessions in each of the last two full weeks, one so far this week.
        var dates: [Date] = []
        for w in 1...2 { for d in [0, 2, 4] { dates.append(cal.date(byAdding: .day, value: d - 7 * w, to: date(0))!) } }
        dates.append(date(0))
        let s = Streak.weekly(sessionDates: dates, now: date(2), calendar: cal)
        XCTAssertEqual(s.streak, 2)
        XCTAssertEqual(s.thisWeek, 1)
        let full = Streak.weekly(sessionDates: dates + [date(1), date(2)], now: date(2), calendar: cal)
        XCTAssertEqual(full.streak, 3)
    }
}

final class FormatTests: XCTestCase {
    func testParseAcceptsCommaDecimal() {
        XCTAssertEqual(Format.parse("62,5"), 62.5)
        XCTAssertEqual(Format.parse(" 40 "), 40)
        XCTAssertNil(Format.parse("abc"))
    }

    func testCSVEscape() {
        XCTAssertEqual(ExportSnapshot.escape("plain"), "plain")
        XCTAssertEqual(ExportSnapshot.escape("a,b"), "\"a,b\"")
        XCTAssertEqual(ExportSnapshot.escape("say \"hi\""), "\"say \"\"hi\"\"\"")
    }

    func testSeedProgramMatchesSpec() {
        XCTAssertEqual(Seed.program.map(\.name), ["Upper 1", "Lower", "Upper 2"])
        XCTAssertEqual(Seed.program.map(\.weekday), [1, 3, 5])
        XCTAssertEqual(Seed.program[2].exercises.count, 6)
        XCTAssertEqual(Seed.program[2].exercises[4].sets, 2)
        XCTAssertTrue(Seed.program[2].exercises[0].failure)
        XCTAssertEqual(Seed.program[1].exercises[1].alt, "Back Extension")
    }
}
