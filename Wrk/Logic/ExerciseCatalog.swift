import Foundation

/// What an exercise looks like and works: an SF Symbol figure, target muscles, equipment and one form cue.
/// Matched by keywords, so exercises you add or rename still get a sensible card.
struct ExerciseInfo: Hashable {
    var symbol: String
    var muscles: [String]
    var equipment: String
    var cue: String
}

enum ExerciseCatalog {
    private struct Rule {
        var all: [String]
        var info: ExerciseInfo
    }

    private static let rules: [Rule] = [
        Rule(all: ["incline", "press"], info: .init(symbol: "figure.strengthtraining.traditional", muscles: ["Upper chest", "Front delts", "Triceps"], equipment: "Machine", cue: "Shoulder blades back and down, press up and slightly in.")),
        Rule(all: ["bench"], info: .init(symbol: "figure.strengthtraining.traditional", muscles: ["Chest", "Front delts", "Triceps"], equipment: "Barbell", cue: "Bar to mid-chest, elbows about 45°, feet planted.")),
        Rule(all: ["chest press"], info: .init(symbol: "figure.strengthtraining.traditional", muscles: ["Chest", "Front delts", "Triceps"], equipment: "Machine", cue: "Shoulder blades pinned, press without locking out hard.")),
        Rule(all: ["shoulder press"], info: .init(symbol: "figure.strengthtraining.functional", muscles: ["Shoulders", "Triceps"], equipment: "Machine", cue: "Ribs down, press to just short of lockout.")),
        Rule(all: ["pull"], info: .init(symbol: "figure.climbing", muscles: ["Lats", "Upper back", "Biceps"], equipment: "Bodyweight", cue: "Start from a full hang, drive elbows down, chin over the bar.")),
        Rule(all: ["row"], info: .init(symbol: "figure.rower", muscles: ["Upper back", "Lats", "Biceps"], equipment: "Cable", cue: "Chest tall, pull elbows back, squeeze, slow return.")),
        Rule(all: ["leg curl"], info: .init(symbol: "figure.flexibility", muscles: ["Hamstrings"], equipment: "Machine", cue: "Hips down on the pad, curl all the way, lower slowly.")),
        Rule(all: ["preacher"], info: .init(symbol: "dumbbell.fill", muscles: ["Biceps"], equipment: "Machine", cue: "Upper arm flat on the pad, no swinging, full stretch.")),
        Rule(all: ["curl"], info: .init(symbol: "dumbbell.fill", muscles: ["Biceps", "Forearms"], equipment: "Cable", cue: "Elbows pinned to your sides, full stretch at the bottom.")),
        Rule(all: ["overhead", "tricep"], info: .init(symbol: "figure.strengthtraining.functional", muscles: ["Triceps (long head)"], equipment: "Cable", cue: "Elbows in and pointing up, stretch deep behind your head.")),
        Rule(all: ["tricep"], info: .init(symbol: "figure.strengthtraining.functional", muscles: ["Triceps"], equipment: "Cable", cue: "Elbows still at your sides, push to full lockout, control up.")),
        Rule(all: ["squat"], info: .init(symbol: "figure.cross.training", muscles: ["Quads", "Glutes"], equipment: "Machine", cue: "Feet shoulder width, sit deep, drive through mid-foot.")),
        Rule(all: ["hip thrust"], info: .init(symbol: "figure.core.training", muscles: ["Glutes", "Hamstrings"], equipment: "Machine", cue: "Chin tucked, drive hips up, pause and squeeze at the top.")),
        Rule(all: ["back extension"], info: .init(symbol: "figure.core.training", muscles: ["Glutes", "Lower back", "Hamstrings"], equipment: "Bench", cue: "Hinge at the hips and squeeze your glutes to come up.")),
        Rule(all: ["leg extension"], info: .init(symbol: "figure.step.training", muscles: ["Quads"], equipment: "Machine", cue: "Pause at the top, lower in two to three seconds.")),
        Rule(all: ["calf"], info: .init(symbol: "figure.step.training", muscles: ["Calves"], equipment: "Machine", cue: "Full stretch at the bottom, pause at the top.")),
        Rule(all: ["lateral"], info: .init(symbol: "figure.arms.open", muscles: ["Side delts"], equipment: "Machine", cue: "Lead with the elbows, raise to shoulder height.")),
        Rule(all: ["pec deck"], info: .init(symbol: "figure.arms.open", muscles: ["Rear delts", "Upper back"], equipment: "Machine", cue: "Soft elbows, sweep back, squeeze the shoulder blades.")),
        Rule(all: ["fly"], info: .init(symbol: "figure.arms.open", muscles: ["Chest"], equipment: "Machine", cue: "Soft elbows, hug a tree, squeeze in the middle.")),
        Rule(all: ["deadlift"], info: .init(symbol: "figure.strengthtraining.traditional", muscles: ["Hamstrings", "Glutes", "Back"], equipment: "Barbell", cue: "Bar over mid-foot, flat back, push the floor away.")),
    ]

    private static var cache: [String: ExerciseInfo] = [:]

    static func info(for name: String) -> ExerciseInfo {
        let key = name.lowercased()
        if let hit = cache[key] { return hit }
        var info = rules.first { rule in rule.all.allSatisfy { key.contains($0) } }?.info
            ?? ExerciseInfo(symbol: "dumbbell.fill", muscles: [], equipment: "Strength", cue: "")
        // Equipment named in the exercise wins over the default.
        if key.contains("cable") { info.equipment = "Cable" }
        else if key.contains("machine") { info.equipment = "Machine" }
        else if key.contains("barbell") { info.equipment = "Barbell" }
        else if key.contains("dumbbell") { info.equipment = "Dumbbell" }
        else if key.contains("assisted") { info.equipment = "Assisted" }
        cache[key] = info
        return info
    }
}
