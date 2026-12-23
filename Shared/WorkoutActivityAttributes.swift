import ActivityKit
import Foundation

/// Inhalt der Live-Aktivität (Sperrbildschirm und Dynamic Island) während des Trainings.
struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var exercise: String
        var detail: String
        var doneSets: Int
        var totalSets: Int
        /// Laufende Pause, sonst nil.
        var restStart: Date?
        var restEnd: Date?
    }

    var title: String
    var startedAt: Date
}
