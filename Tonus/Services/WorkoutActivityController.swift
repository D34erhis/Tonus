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
        activity = try? Activity.request(attributes: WorkoutActivityAttributes(title: title, startedAt: startedAt), content: ActivityContent(state: state, staleDate: nil))
    }

    func update(_ state: WorkoutActivityAttributes.ContentState) {
        guard let activity else { return }
        let content = ActivityContent(state: state, staleDate: state.restEnd?.addingTimeInterval(600))
        Task { await activity.update(content) }
    }

    func end() {
        activity = nil
        Task {
            for running in Activity<WorkoutActivityAttributes>.activities { await running.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
