import Foundation
import SwiftData

enum Seed {
    struct E { var name: String; var alt: String? = nil; var sets: Int; var min: Int; var max: Int; var failure = false; var bodyweight = false }

    /// naif's program, preloaded exactly. Weekdays: 1 = Sunday, 3 = Tuesday, 5 = Thursday.
    static let program: [(name: String, weekday: Int, exercises: [E])] = [
        ("Upper 1", 1, [
            E(name: "Barbell Bench Press", sets: 3, min: 6, max: 10),
            E(name: "Seated Cable Row", sets: 3, min: 8, max: 12),
            E(name: "Machine Shoulder Press", sets: 3, min: 8, max: 12),
            E(name: "Cable Bicep Curl", sets: 3, min: 10, max: 15),
            E(name: "Cable Tricep Pushdown", sets: 3, min: 10, max: 15),
        ]),
        ("Lower", 3, [
            E(name: "Hack Squat", sets: 3, min: 6, max: 10),
            E(name: "Hip Thrust Machine", alt: "Back Extension", sets: 3, min: 8, max: 12),
            E(name: "Leg Curl", sets: 3, min: 10, max: 15),
            E(name: "Leg Extension", sets: 3, min: 10, max: 15),
            E(name: "Calf Raise Machine", sets: 3, min: 10, max: 15),
        ]),
        ("Upper 2", 5, [
            E(name: "Pull-Ups", alt: "Assisted Pull-Up", sets: 3, min: 0, max: 0, failure: true, bodyweight: true),
            E(name: "Incline Chest Press Machine", sets: 3, min: 8, max: 12),
            E(name: "Lateral Raise Machine", alt: "Cable Lateral Raise", sets: 3, min: 10, max: 15),
            E(name: "Reverse Pec Deck", sets: 3, min: 12, max: 15),
            E(name: "Preacher Curl Machine", sets: 2, min: 10, max: 15),
            E(name: "Overhead Cable Tricep Extension", sets: 2, min: 10, max: 15),
        ]),
    ]

    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<ProgramDay>())) ?? 0
        guard count == 0, !UserDefaults.standard.bool(forKey: Pref.seeded) else { return }
        insertProgram(context)
        context.insert(ProteinPreset(name: "3 eggs", grams: 18, order: 0))
        try? context.save()
        UserDefaults.standard.set(true, forKey: Pref.seeded)
    }

    @MainActor
    static func insertProgram(_ context: ModelContext) {
        for (order, day) in program.enumerated() {
            let d = ProgramDay(name: day.name, weekday: day.weekday, order: order)
            context.insert(d)
            for (i, e) in day.exercises.enumerated() {
                let t = ExerciseTemplate(name: e.name, alternative: e.alt, sets: e.sets, repMin: e.min, repMax: e.max,
                                         toFailure: e.failure, isBodyweight: e.bodyweight, order: i)
                t.day = d
                context.insert(t)
            }
        }
    }

    /// Eight weeks of believable history, used only for screenshots and previews (launch with -demoData).
    @MainActor
    static func insertDemoData(_ context: ModelContext, now: Date = .now) {
        insertProgram(context)
        context.insert(ProteinPreset(name: "3 eggs", grams: 18, order: 0))
        context.insert(ProteinPreset(name: "Chicken 150 g", grams: 45, order: 1))
        context.insert(ProteinPreset(name: "Greek yogurt", grams: 20, order: 2))
        let cal = Streak.calendar()
        let days = (try? context.fetch(FetchDescriptor<ProgramDay>(sortBy: [SortDescriptor(\.order)]))) ?? []
        let base: [String: Double] = [
            "Barbell Bench Press": 40, "Seated Cable Row": 45, "Machine Shoulder Press": 25, "Cable Bicep Curl": 15,
            "Cable Tricep Pushdown": 17.5, "Hack Squat": 50, "Hip Thrust Machine": 60, "Leg Curl": 30, "Leg Extension": 35,
            "Calf Raise Machine": 40, "Pull-Ups": -20, "Incline Chest Press Machine": 30, "Lateral Raise Machine": 15,
            "Reverse Pec Deck": 25, "Preacher Curl Machine": 20, "Overhead Cable Tricep Extension": 15,
        ]
        let weekStart = Streak.weekStart(now, calendar: cal)
        for week in (1...8).reversed() {
            guard let ws = cal.date(byAdding: .weekOfYear, value: -week, to: weekStart) else { continue }
            for day in days {
                // Skip one session in week 5 to make the streak realistic.
                if week == 5 && day.weekday == 5 { continue }
                guard let date = cal.date(byAdding: .day, value: day.weekday - 1, to: ws),
                      let start = cal.date(bySettingHour: 18, minute: 30, second: 0, of: date) else { continue }
                let session = WorkoutSession(dayName: day.name, dayID: day.id, startedAt: start,
                                             endedAt: start.addingTimeInterval(Double(52 + week) * 60))
                context.insert(session)
                let progress = Double(8 - week)
                for (order, ex) in day.sortedExercises.enumerated() {
                    // Shoulder press stalls for the last 4 weeks to show the stalled flag.
                    let stall = ex.name == "Machine Shoulder Press" && week <= 4
                    let step = ex.isBodyweight ? 2.5 : (ex.repMin <= 6 ? 2.5 : 1.25)
                    let w = (base[ex.name] ?? 20) + (stall ? 4 : progress) * step
                    for i in 0..<ex.sets {
                        let reps = ex.toFailure ? max(4, 9 - i) : min(ex.repMax, ex.repMin + (8 - week) % (ex.repMax - ex.repMin + 1) - i / 2)
                        let log = SetLog(exerciseName: ex.name, exerciseOrder: order, setIndex: i, weight: w, reps: reps,
                                         isBodyweight: ex.isBodyweight, plannedSets: ex.sets, repMin: ex.repMin,
                                         repMax: ex.repMax, toFailure: ex.toFailure, isPR: i == 0 && week == 1 && !stall)
                        log.session = session
                        context.insert(log)
                    }
                }
            }
            if let weigh = cal.date(byAdding: .day, value: 5, to: ws) {
                context.insert(BodyWeightEntry(date: weigh, kg: 57 + Double(8 - week) * 0.28 + (week % 2 == 0 ? 0.1 : -0.05)))
            }
        }
        for m in 0..<3 {
            if let d = cal.date(byAdding: .month, value: -m, to: now) {
                context.insert(WaistEntry(date: d, cm: 71 + Double(m) * 0.4))
            }
        }
        for offset in 0..<7 {
            guard let d = cal.date(byAdding: .day, value: -offset, to: now) else { continue }
            let grams = offset == 0 ? [18, 30, 25] : [18, 45, 30, offset % 3 == 0 ? 10 : 35]
            for g in grams { context.insert(ProteinEntry(date: d, grams: g, label: g == 18 ? "3 eggs" : "+\(g) g")) }
        }
        try? context.save()
    }
}
