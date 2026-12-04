import Foundation
import SwiftData

// MARK: - Program

@Model
final class ProgramDay {
    var id: UUID = UUID()
    var name: String = ""
    /// Calendar weekday: 1 = Sunday … 7 = Saturday.
    var weekday: Int = 1
    var order: Int = 0
    @Relationship(deleteRule: .cascade, inverse: \ExerciseTemplate.day)
    var exercises: [ExerciseTemplate] = []

    init(name: String, weekday: Int, order: Int) {
        self.name = name
        self.weekday = weekday
        self.order = order
    }

    var sortedExercises: [ExerciseTemplate] {
        exercises.sorted { $0.order < $1.order }
    }

    var scheduled: ScheduledDay {
        ScheduledDay(id: id, name: name, weekday: weekday)
    }
}

@Model
final class ExerciseTemplate {
    var id: UUID = UUID()
    var name: String = ""
    var alternative: String?
    var sets: Int = 3
    var repMin: Int = 8
    var repMax: Int = 12
    /// "Max reps" exercises (for example Pull-Ups) have no rep range.
    var toFailure: Bool = false
    /// Reps only, with optional added (+) or assist (−) weight.
    var isBodyweight: Bool = false
    var order: Int = 0
    var day: ProgramDay?

    init(name: String, alternative: String? = nil, sets: Int, repMin: Int, repMax: Int,
         toFailure: Bool = false, isBodyweight: Bool = false, order: Int) {
        self.name = name
        self.alternative = alternative
        self.sets = sets
        self.repMin = repMin
        self.repMax = repMax
        self.toFailure = toFailure
        self.isBodyweight = isBodyweight
        self.order = order
    }

    var repText: String {
        toFailure ? "\(sets) × max" : "\(sets) × \(repMin)–\(repMax)"
    }
}

// MARK: - Sessions

@Model
final class WorkoutSession {
    var id: UUID = UUID()
    var dayName: String = ""
    var dayID: UUID?
    var startedAt: Date = Date()
    var endedAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \SetLog.session)
    var sets: [SetLog] = []

    init(dayName: String, dayID: UUID?, startedAt: Date, endedAt: Date) {
        self.dayName = dayName
        self.dayID = dayID
        self.startedAt = startedAt
        self.endedAt = endedAt
    }

    var duration: TimeInterval { max(0, endedAt.timeIntervalSince(startedAt)) }

    var sortedSets: [SetLog] {
        sets.sorted { ($0.exerciseOrder, $0.setIndex) < ($1.exerciseOrder, $1.setIndex) }
    }

    /// Total kg lifted (weight × reps) across weighted sets.
    var volume: Double {
        sets.filter { !$0.isBodyweight }.reduce(0) { $0 + $1.weight * Double($1.reps) }
    }

    var prCount: Int { sets.filter(\.isPR).count }
}

@Model
final class SetLog {
    var exerciseName: String = ""
    var exerciseOrder: Int = 0
    var setIndex: Int = 0
    /// kg. For bodyweight exercises: added weight (+) or assistance (−).
    var weight: Double = 0
    var reps: Int = 0
    var isBodyweight: Bool = false
    var plannedSets: Int = 3
    var repMin: Int = 0
    var repMax: Int = 0
    var toFailure: Bool = false
    var isPR: Bool = false
    var session: WorkoutSession?

    init(exerciseName: String, exerciseOrder: Int, setIndex: Int, weight: Double, reps: Int,
         isBodyweight: Bool, plannedSets: Int, repMin: Int, repMax: Int, toFailure: Bool, isPR: Bool) {
        self.exerciseName = exerciseName
        self.exerciseOrder = exerciseOrder
        self.setIndex = setIndex
        self.weight = weight
        self.reps = reps
        self.isBodyweight = isBodyweight
        self.plannedSets = plannedSets
        self.repMin = repMin
        self.repMax = repMax
        self.toFailure = toFailure
        self.isPR = isPR
    }
}

// MARK: - Body

@Model
final class BodyWeightEntry {
    var date: Date = Date()
    var kg: Double = 0
    init(date: Date, kg: Double) { self.date = date; self.kg = kg }
}

@Model
final class WaistEntry {
    var date: Date = Date()
    var cm: Double = 0
    init(date: Date, cm: Double) { self.date = date; self.cm = cm }
}

@Model
final class ProgressPhoto {
    var date: Date = Date()
    @Attribute(.externalStorage) var imageData: Data = Data()
    init(date: Date, imageData: Data) { self.date = date; self.imageData = imageData }
}

// MARK: - Protein

@Model
final class ProteinEntry {
    var date: Date = Date()
    var grams: Int = 0
    var label: String = ""
    init(date: Date, grams: Int, label: String) { self.date = date; self.grams = grams; self.label = label }
}

@Model
final class ProteinPreset {
    var name: String = ""
    var grams: Int = 0
    var order: Int = 0
    init(name: String, grams: Int, order: Int) { self.name = name; self.grams = grams; self.order = order }
}

enum WrkSchema {
    static let models: [any PersistentModel.Type] = [
        ProgramDay.self, ExerciseTemplate.self, WorkoutSession.self, SetLog.self,
        BodyWeightEntry.self, WaistEntry.self, ProgressPhoto.self, ProteinEntry.self, ProteinPreset.self,
    ]
}
