import ActivityKit
import SwiftUI
import WidgetKit

@main
struct TonusWidgets: WidgetBundle {
    var body: some Widget { WorkoutLiveActivity() }
}

/// Training auf dem Sperrbildschirm und in der Dynamic Island: Pause, Übung und nächster Satz.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
            LockScreenView(context: context)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.75))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.shown.exercise).font(.headline).lineLimit(1)
                        Text(context.shown.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) { Countdown(state: context.shown, startedAt: context.attributes.startedAt).font(.title2.weight(.heavy).width(.expanded)).frame(maxWidth: 96, alignment: .trailing) }
                DynamicIslandExpandedRegion(.bottom) { SetProgress(state: context.shown) }
            } compactLeading: {
                Image(systemName: context.shown.restEnd == nil ? "dumbbell.fill" : "timer").foregroundStyle(context.shown.restEnd == nil ? Plates.red : Plates.blue)
            } compactTrailing: {
                Countdown(state: context.shown, startedAt: context.attributes.startedAt).font(.caption.weight(.bold)).frame(maxWidth: 46)
            } minimal: {
                Image(systemName: context.shown.restEnd == nil ? "dumbbell.fill" : "timer").foregroundStyle(context.shown.restEnd == nil ? Plates.red : Plates.blue)
            }
        }
    }
}

private extension ActivityViewContext where Attributes == WorkoutActivityAttributes {
    /// Nach dem Ende der Pause gilt der Stand als veraltet, dann zählt nur noch die Trainingsdauer.
    var shown: WorkoutActivityAttributes.ContentState {
        var copy = state
        if isStale { copy.restStart = nil; copy.restEnd = nil }
        return copy
    }
}

private enum Plates {
    static let red = Color(red: 0.91, green: 0.263, blue: 0.184)
    static let blue = Color(red: 0.29, green: 0.525, blue: 0.933)
    static let green = Color(red: 0.137, green: 0.647, blue: 0.384)
}

private struct LockScreenView: View {
    let context: ActivityViewContext<WorkoutActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(context.shown.exercise).font(.headline).lineLimit(1)
                    Text(context.shown.detail).font(.subheadline).opacity(0.7).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Countdown(state: context.shown, startedAt: context.attributes.startedAt).font(.title.weight(.heavy).width(.expanded))
                    Text(context.shown.restEnd == nil ? "Dauer" : "Pause").font(.caption).opacity(0.7)
                }
            }
            SetProgress(state: context.shown)
        }
        .foregroundStyle(.white)
    }
}

/// Während der Pause ein Countdown, sonst die Trainingsdauer.
private struct Countdown: View {
    let state: WorkoutActivityAttributes.ContentState
    let startedAt: Date

    var body: some View {
        Group {
            if let start = state.restStart, let end = state.restEnd, end > start {
                Text(timerInterval: start ... end, countsDown: true).foregroundStyle(Plates.blue)
            } else {
                Text(startedAt, style: .timer)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
    }
}

private struct SetProgress: View {
    let state: WorkoutActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let start = state.restStart, let end = state.restEnd, end > start {
                ProgressView(timerInterval: start ... end, countsDown: true, label: { EmptyView() }, currentValueLabel: { EmptyView() }).tint(Plates.blue)
            } else {
                ProgressView(value: Double(state.doneSets), total: Double(max(1, state.totalSets))).tint(Plates.red)
            }
            Text("\(state.doneSets) von \(state.totalSets) Sätzen").font(.caption).opacity(0.7)
        }
    }
}
