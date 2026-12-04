import Foundation
import SwiftData

/// Past sets grouped by exercise, read once from SwiftData and turned into plain values.
struct HistoryIndex {
    private(set) var byExercise: [String: [ExerciseHistoryEntry]] = [:]

    static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    init(sessions: [WorkoutSession]) {
        var map: [String: [ExerciseHistoryEntry]] = [:]
        for session in sessions {
            let grouped = Dictionary(grouping: session.sets) { Self.key($0.exerciseName) }
            for (key, logs) in grouped {
                let ordered = logs.sorted { $0.setIndex < $1.setIndex }
                guard let first = ordered.first else { continue }
                map[key, default: []].append(ExerciseHistoryEntry(
                    date: session.startedAt,
                    sets: ordered.map { LoggedSet(weight: $0.weight, reps: $0.reps) },
                    plannedSets: first.plannedSets,
                    repMax: first.repMax,
                    toFailure: first.toFailure))
            }
        }
        for key in map.keys { map[key]?.sort { $0.date < $1.date } }
        byExercise = map
    }

    @MainActor
    init(context: ModelContext) {
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
        self.init(sessions: sessions)
    }

    func history(for name: String) -> [ExerciseHistoryEntry] {
        byExercise[Self.key(name)] ?? []
    }

    func last(for name: String) -> ExerciseHistoryEntry? {
        history(for: name).last
    }

    func allSets(for name: String) -> [LoggedSet] {
        history(for: name).flatMap(\.sets)
    }

    /// Every exercise name that has history, in display form.
    func names(from sessions: [WorkoutSession]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for s in sessions.sorted(by: { $0.startedAt > $1.startedAt }) {
            for log in s.sortedSets where seen.insert(Self.key(log.exerciseName)).inserted {
                out.append(log.exerciseName)
            }
        }
        return out
    }
}
