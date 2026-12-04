import ActivityKit
import Foundation

/// Live Activity shown on the Lock Screen and in the Dynamic Island while a rest timer runs.
struct RestActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startDate: Date
        var endDate: Date
        /// For example "Set 2 of 3".
        var nextSet: String
    }

    var exerciseName: String
    /// AccentChoice raw value, so the Lock Screen uses the colour picked in the app.
    var accent: String = "volt"
}
