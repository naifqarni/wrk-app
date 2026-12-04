import Foundation
import Observation
import SwiftData

struct ActiveSet: Codable, Identifiable, Hashable {
    var id = UUID()
    var weight: Double
    var reps: Int
    var done = false
    var isPR = false
    /// Bodyweight exercises: the weight is assistance (stored negative) rather than added load.
    var assist = false
    /// What this set was last session.
    var previous: LoggedSet?
}

struct ActiveExercise: Codable, Identifiable, Hashable {
    var id = UUID()
    var templateID: UUID?
    var primaryName: String
    var alternative: String?
    var usingAlternative = false
    var plannedSets: Int
    var repMin: Int
    var repMax: Int
    var toFailure: Bool
    var isBodyweight: Bool
    var sets: [ActiveSet]
    /// Double progression: last time every set hit the top of the range.
    var suggestIncrease = false
    var stalled = false

    var name: String { usingAlternative ? (alternative ?? primaryName) : primaryName }
    var doneCount: Int { sets.filter(\.done).count }
    var isComplete: Bool { !sets.isEmpty && sets.allSatisfy(\.done) }
    var repText: String { toFailure ? "\(plannedSets) × max" : "\(plannedSets) × \(repMin)–\(repMax)" }
}

struct ActiveWorkoutState: Codable {
    var dayID: UUID?
    var dayName: String
    var startedAt: Date
    var exercises: [ActiveExercise]
    var currentIndex: Int = 0
}

struct WorkoutSummary: Identifiable, Hashable {
    struct Record: Hashable, Identifiable {
        var id = UUID()
        var exercise: String
        var set: LoggedSet
        var bodyweight: Bool
    }
    var id = UUID()
    var dayName: String
    var duration: TimeInterval
    var volume: Double
    var sets: Int
    var exercises: Int
    var records: [Record]
}

/// Holds the workout in progress. Lives at app level, so folding or unfolding (a size change) never loses state.
/// Every change is also written to disk, so a crash or relaunch resumes the workout.
@MainActor
@Observable
final class WorkoutController {
    var state: ActiveWorkoutState? { didSet { schedulePersist() } }
    var isPresented = false
    var summary: WorkoutSummary?
    let timer = RestTimer()

    /// Haptic and animation triggers.
    private(set) var setCompletedTick = 0
    private(set) var prTick = 0
    private(set) var lastPRSetID: UUID?

    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var history = HistoryIndex(sessions: [])
    private let fileURL: URL = {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "active-workout.json")
    }()

    func configure(context: ModelContext) {
        self.context = context
        history = HistoryIndex(context: context)
        // Demo/screenshot runs start clean (their in-memory data has new ids every launch).
        if ProcessInfo.processInfo.arguments.contains("-demoData") { return }
        if state == nil, let data = try? Data(contentsOf: fileURL),
           let restored = try? JSONDecoder().decode(ActiveWorkoutState.self, from: data) {
            state = restored
        }
    }

    var contextForTests: ModelContext? { context }

    var current: ActiveExercise? {
        guard let state, state.exercises.indices.contains(state.currentIndex) else { return nil }
        return state.exercises[state.currentIndex]
    }

    // MARK: Start

    /// Set when starting a workout would replace a different one in progress (the UI asks first).
    var pendingStart: ProgramDay?

    func start(_ day: ProgramDay, force: Bool = false) {
        pendingStart = nil
        if let state, state.dayID == day.id { isPresented = true; return }
        if state != nil, !force { pendingStart = day; return }
        if let context { history = HistoryIndex(context: context) }
        let exercises = day.sortedExercises.map { makeExercise(from: $0) }
        timer.skip()
        summary = nil
        state = ActiveWorkoutState(dayID: day.id, dayName: day.name, startedAt: .now, exercises: exercises)
        isPresented = true
    }

    private func makeExercise(from t: ExerciseTemplate) -> ActiveExercise {
        var ex = ActiveExercise(templateID: t.id, primaryName: t.name, alternative: t.alternative,
                                plannedSets: max(1, t.sets), repMin: t.repMin, repMax: t.repMax,
                                toFailure: t.toFailure, isBodyweight: t.isBodyweight, sets: [])
        fill(&ex)
        return ex
    }

    /// Prefills not-yet-done sets from the last session of the exercise's current name.
    private func fill(_ ex: inout ActiveExercise) {
        let past = history.history(for: ex.name)
        let last = past.last
        ex.suggestIncrease = Progression.shouldIncreaseWeight(last: last)
        ex.stalled = Progression.isStalled(past, now: .now)
        let count = max(ex.plannedSets, ex.sets.count)
        var sets: [ActiveSet] = []
        for i in 0..<count {
            let previous = Progression.prefill(index: i, last: last)
            if i < ex.sets.count, ex.sets[i].done {
                var kept = ex.sets[i]
                kept.previous = previous
                sets.append(kept)
            } else {
                let defaultReps = ex.toFailure ? 8 : ex.repMin
                sets.append(ActiveSet(id: i < ex.sets.count ? ex.sets[i].id : UUID(),
                                      weight: previous?.weight ?? 0,
                                      reps: previous?.reps ?? defaultReps,
                                      assist: (previous?.weight ?? 0) < 0,
                                      previous: previous))
            }
        }
        ex.sets = sets
    }

    // MARK: Editing

    private func indices(_ exerciseID: UUID, _ setID: UUID? = nil) -> (Int, Int?)? {
        guard let e = state?.exercises.firstIndex(where: { $0.id == exerciseID }) else { return nil }
        guard let setID else { return (e, nil) }
        guard let s = state?.exercises[e].sets.firstIndex(where: { $0.id == setID }) else { return nil }
        return (e, s)
    }

    func setWeight(_ value: Double, exercise: UUID, set: UUID) {
        guard case let (e, s?)? = indices(exercise, set) else { return }
        state?.exercises[e].sets[s].weight = value
    }

    func setReps(_ value: Int, exercise: UUID, set: UUID) {
        guard case let (e, s?)? = indices(exercise, set) else { return }
        state?.exercises[e].sets[s].reps = max(0, value)
    }

    func toggleAssist(exercise: UUID, set: UUID) {
        guard case let (e, s?)? = indices(exercise, set) else { return }
        state?.exercises[e].sets[s].assist.toggle()
        let w = abs(state?.exercises[e].sets[s].weight ?? 0)
        state?.exercises[e].sets[s].weight = (state?.exercises[e].sets[s].assist ?? false) ? -w : w
    }

    func select(_ index: Int) {
        guard let state, state.exercises.indices.contains(index) else { return }
        self.state?.currentIndex = index
    }

    func select(exercise id: UUID) {
        if case let (e, _)? = indices(id) { select(e) }
    }

    /// Adds `delta` kg to every set not yet done (used by "Increase weight").
    func bump(exercise: UUID, by delta: Double) {
        guard case let (e, _)? = indices(exercise), var ex = state?.exercises[e] else { return }
        for i in ex.sets.indices where !ex.sets[i].done { ex.sets[i].weight = max(-200, ex.sets[i].weight + delta) }
        ex.suggestIncrease = false
        state?.exercises[e] = ex
    }

    func addSet(exercise: UUID) {
        guard case let (e, _)? = indices(exercise), var ex = state?.exercises[e] else { return }
        let template = ex.sets.last
        ex.sets.append(ActiveSet(weight: template?.weight ?? 0, reps: template?.reps ?? ex.repMin,
                                 assist: template?.assist ?? false))
        state?.exercises[e] = ex
    }

    func removeSet(exercise: UUID, set: UUID) {
        guard case let (e, s?)? = indices(exercise, set), (state?.exercises[e].sets.count ?? 0) > 1 else { return }
        state?.exercises[e].sets.remove(at: s)
    }

    /// Swaps between the listed exercise and its alternative, and reloads last-session values.
    func swap(exercise: UUID) {
        guard case let (e, _)? = indices(exercise), var ex = state?.exercises[e], ex.alternative != nil else { return }
        ex.usingAlternative.toggle()
        fill(&ex)
        state?.exercises[e] = ex
    }

    /// Checks or unchecks a set. Checking starts the rest timer and may mark a personal record.
    func toggle(exercise: UUID, set: UUID) {
        guard case let (e, s?)? = indices(exercise, set), var ex = state?.exercises[e] else { return }
        var item = ex.sets[s]
        item.done.toggle()
        if item.done {
            let past = history.allSets(for: ex.name)
            let earlierToday = ex.sets.enumerated().filter { $0.offset != s && $0.element.done }
                .map { LoggedSet(weight: $0.element.weight, reps: $0.element.reps) }
            let logged = LoggedSet(weight: item.weight, reps: item.reps)
            item.isPR = !past.isEmpty && Progression.isPersonalRecord(logged, history: past + earlierToday)
        } else {
            item.isPR = false
        }
        ex.sets[s] = item
        state?.exercises[e] = ex

        guard item.done else { return }
        if item.isPR {
            lastPRSetID = item.id
            prTick += 1
        } else {
            setCompletedTick += 1
        }
        startRest(after: e)
    }

    private func startRest(after e: Int) {
        guard let state else { return }
        let ex = state.exercises[e]
        if let next = ex.sets.firstIndex(where: { !$0.done }) {
            timer.start(exercise: ex.name, nextSet: "Set \(next + 1) of \(ex.sets.count)")
        } else if let nextIndex = nextIncomplete(after: e) {
            let nextEx = state.exercises[nextIndex]
            timer.start(exercise: nextEx.name, nextSet: "Set 1 of \(nextEx.sets.count)")
            self.state?.currentIndex = nextIndex
        } else {
            timer.start(exercise: "Last set done", nextSet: "Finish when ready")
        }
    }

    private func nextIncomplete(after e: Int) -> Int? {
        guard let state else { return nil }
        let order = Array(state.exercises.indices[(e + 1)...]) + Array(state.exercises.indices[..<e])
        return order.first { !state.exercises[$0].isComplete }
    }

    // MARK: Finish

    var completedSetCount: Int {
        state?.exercises.reduce(0) { $0 + $1.doneCount } ?? 0
    }

    /// Saves the session. Returns false when no set was completed.
    @discardableResult
    func finish() -> Bool {
        guard let state, let context, completedSetCount > 0 else { return false }
        let end = Date.now
        let session = WorkoutSession(dayName: state.dayName, dayID: state.dayID, startedAt: state.startedAt, endedAt: end)
        context.insert(session)
        var records: [WorkoutSummary.Record] = []
        var allSets: [LoggedSet] = []
        var exercisesDone = 0
        for (order, ex) in state.exercises.enumerated() {
            let done = ex.sets.filter(\.done)
            if !done.isEmpty { exercisesDone += 1 }
            for (i, set) in done.enumerated() {
                let log = SetLog(exerciseName: ex.name, exerciseOrder: order, setIndex: i, weight: set.weight,
                                 reps: set.reps, isBodyweight: ex.isBodyweight, plannedSets: ex.plannedSets,
                                 repMin: ex.repMin, repMax: ex.repMax, toFailure: ex.toFailure, isPR: set.isPR)
                log.session = session
                context.insert(log)
                if !ex.isBodyweight { allSets.append(LoggedSet(weight: set.weight, reps: set.reps)) }
            }
            if let best = done.filter(\.isPR).map({ LoggedSet(weight: $0.weight, reps: $0.reps) }).max(by: { Progression.isBetter($1, than: $0) }) {
                records.append(.init(exercise: ex.name, set: best, bodyweight: ex.isBodyweight))
            }
        }
        try? context.save()
        timer.skip()
        summary = WorkoutSummary(dayName: state.dayName, duration: end.timeIntervalSince(state.startedAt),
                                 volume: Progression.volume(allSets), sets: completedSetCount,
                                 exercises: exercisesDone, records: records)
        self.state = nil
        history = HistoryIndex(context: context)
        return true
    }

    func discard() {
        timer.skip()
        state = nil
        summary = nil
        isPresented = false
    }

    func closeSummary() {
        summary = nil
        isPresented = false
    }

    // MARK: Persistence

    @ObservationIgnored private var persistTask: Task<Void, Never>?

    /// Typing a weight changes state on every keystroke; write to disk at most every half second, off the main thread.
    private func schedulePersist() {
        persistTask?.cancel()
        let url = fileURL
        guard let state else {
            persistTask = nil
            Task.detached(priority: .utility) { try? FileManager.default.removeItem(at: url) }
            return
        }
        persistTask = Task { [state] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let data = try? JSONEncoder().encode(state) else { return }
            await Task.detached(priority: .utility) { try? data.write(to: url, options: .atomic) }.value
        }
    }

    /// Writes immediately (when the app goes to the background).
    func flush() {
        persistTask?.cancel()
        guard let state, let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
