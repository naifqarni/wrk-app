import Foundation
import SwiftData

/// Everything the app stores, as plain values, for JSON and CSV export.
struct ExportSnapshot: Codable {
    struct Exercise: Codable { var name: String; var alternative: String?; var sets: Int; var repMin: Int; var repMax: Int; var maxReps: Bool; var bodyweight: Bool }
    struct Day: Codable { var name: String; var weekday: Int; var exercises: [Exercise] }
    struct LoggedRow: Codable { var exercise: String; var set: Int; var weightKg: Double; var reps: Int; var bodyweight: Bool; var pr: Bool }
    struct Session: Codable { var workout: String; var start: Date; var end: Date; var durationMinutes: Int; var sets: [LoggedRow] }
    struct Measure: Codable { var date: Date; var value: Double }
    struct Protein: Codable { var date: Date; var grams: Int; var label: String }

    var exportedAt = Date.now
    var program: [Day]
    var sessions: [Session]
    var bodyWeightKg: [Measure]
    var waistCm: [Measure]
    var protein: [Protein]
    var proteinTargetGrams: Int
    var startWeightKg: Double
    var goalWeightKg: Double
    var progressPhotoCount: Int

    @MainActor
    static func make(context: ModelContext) -> ExportSnapshot {
        let days = (try? context.fetch(FetchDescriptor<ProgramDay>(sortBy: [SortDescriptor(\.order)]))) ?? []
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startedAt)]))) ?? []
        let weights = (try? context.fetch(FetchDescriptor<BodyWeightEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let waist = (try? context.fetch(FetchDescriptor<WaistEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let protein = (try? context.fetch(FetchDescriptor<ProteinEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
        let photos = (try? context.fetchCount(FetchDescriptor<ProgressPhoto>())) ?? 0
        let d = UserDefaults.standard
        return ExportSnapshot(
            program: days.map { day in
                Day(name: day.name, weekday: day.weekday, exercises: day.sortedExercises.map {
                    Exercise(name: $0.name, alternative: $0.alternative, sets: $0.sets, repMin: $0.repMin,
                             repMax: $0.repMax, maxReps: $0.toFailure, bodyweight: $0.isBodyweight)
                })
            },
            sessions: sessions.map { s in
                Session(workout: s.dayName, start: s.startedAt, end: s.endedAt,
                        durationMinutes: Int((s.duration / 60).rounded()),
                        sets: s.sortedSets.map { LoggedRow(exercise: $0.exerciseName, set: $0.setIndex + 1, weightKg: $0.weight,
                                                     reps: $0.reps, bodyweight: $0.isBodyweight, pr: $0.isPR) })
            },
            bodyWeightKg: weights.map { Measure(date: $0.date, value: $0.kg) },
            waistCm: waist.map { Measure(date: $0.date, value: $0.cm) },
            protein: protein.map { Protein(date: $0.date, grams: $0.grams, label: $0.label) },
            proteinTargetGrams: d.integer(forKey: Pref.proteinTarget),
            startWeightKg: d.double(forKey: Pref.startWeight),
            goalWeightKg: d.double(forKey: Pref.goalWeight),
            progressPhotoCount: photos)
    }

    func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    /// One CSV per table.
    func csvFiles() -> [(name: String, text: String)] {
        let iso = ISO8601DateFormatter()
        func row(_ fields: [String]) -> String { fields.map(Self.escape).joined(separator: ",") }
        var sets = [row(["date", "workout", "exercise", "set", "weight_kg", "reps", "bodyweight", "pr"])]
        var sessionRows = [row(["start", "end", "workout", "duration_min", "sets", "volume_kg"])]
        for s in sessions {
            let volume = s.sets.filter { !$0.bodyweight }.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
            sessionRows.append(row([iso.string(from: s.start), iso.string(from: s.end), s.workout,
                                    "\(s.durationMinutes)", "\(s.sets.count)", Format.kg(volume)]))
            for x in s.sets {
                sets.append(row([iso.string(from: s.start), s.workout, x.exercise, "\(x.set)", Format.kg(x.weightKg),
                                 "\(x.reps)", x.bodyweight ? "yes" : "no", x.pr ? "yes" : "no"]))
            }
        }
        let weights = [row(["date", "kg"])] + bodyWeightKg.map { row([iso.string(from: $0.date), Format.kg($0.value)]) }
        let waist = [row(["date", "cm"])] + waistCm.map { row([iso.string(from: $0.date), Format.kg($0.value)]) }
        let proteinRows = [row(["date", "grams", "label"])] + protein.map { row([iso.string(from: $0.date), "\($0.grams)", $0.label]) }
        return [
            ("wrk-sets.csv", sets.joined(separator: "\n")),
            ("wrk-sessions.csv", sessionRows.joined(separator: "\n")),
            ("wrk-body-weight.csv", weights.joined(separator: "\n")),
            ("wrk-waist.csv", waist.joined(separator: "\n")),
            ("wrk-protein.csv", proteinRows.joined(separator: "\n")),
        ]
    }

    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// Writes the export files to a temporary folder and returns their URLs (for the share sheet).
    func writeFiles() throws -> (json: URL, csv: [URL]) {
        let dir = FileManager.default.temporaryDirectory.appending(path: "wrk-export", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let stamp = exportedAt.formatted(.iso8601.year().month().day())
        let jsonURL = dir.appending(path: "wrk-export-\(stamp).json")
        try json().write(to: jsonURL, options: .atomic)
        var csv: [URL] = []
        for file in csvFiles() {
            let url = dir.appending(path: file.name)
            try Data(file.text.utf8).write(to: url, options: .atomic)
            csv.append(url)
        }
        return (jsonURL, csv)
    }
}
