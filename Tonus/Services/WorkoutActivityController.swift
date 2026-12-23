import ActivityKit
import Foundation

/// Steuert die Live-Aktivität. Ohne Freigabe oder Erweiterung passiert einfach nichts.
@MainActor
final class WorkoutActivityController {
    private var activity: Activity<WorkoutActivityAttributes>?
    var isRunning: Bool { activity != nil }

    func start(title: String, startedAt: Date, state: WorkoutActivityAttributes.ContentState) {
        end()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activity = try? Activity.request(attributes: WorkoutActivityAttributes(title: title, startedAt: startedAt), content: ActivityContent(state: state, staleDate: state.restEnd))
    }

    func update(_ state: WorkoutActivityAttributes.ContentState) {
        guard let activity else { return }
        // Ab dem Ende der Pause gilt der Stand als veraltet. Dann zeigt die Erweiterung wieder die Trainingsdauer,
        // auch wenn die App selbst gerade schläft.
        let content = ActivityContent(state: state, staleDate: state.restEnd)
        Task { await activity.update(content) }
    }

    func end() {
        activity = nil
        // Liste sofort festhalten, sonst beendet die Aufgabe auch eine gerade neu gestartete Aktivität.
        let running = Activity<WorkoutActivityAttributes>.activities
        guard !running.isEmpty else { return }
        Task { for item in running { await item.end(nil, dismissalPolicy: .immediate) } }
    }
}
