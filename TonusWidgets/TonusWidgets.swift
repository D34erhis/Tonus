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
                    Label(context.shown.isResting ? "Pause" : "Dauer", systemImage: context.shown.isResting ? "timer" : "dumbbell.fill")
                        .font(.headline).foregroundStyle(context.shown.isResting ? Plates.blue : Plates.red).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) { Countdown(state: context.shown, startedAt: context.attributes.startedAt).font(.title2.weight(.heavy).width(.expanded)).frame(maxWidth: 110, alignment: .trailing) }
                // Volle Breite, damit auch lange Übungsnamen Platz haben.
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(context.shown.exercise).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                            Text(context.shown.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        SetProgress(state: context.shown)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: context.shown.isResting ? "timer" : "dumbbell.fill").foregroundStyle(context.shown.isResting ? Plates.blue : Plates.red)
            } compactTrailing: {
                Countdown(state: context.shown, startedAt: context.attributes.startedAt).font(.caption.weight(.bold)).frame(maxWidth: 46)
            } minimal: {
                Image(systemName: context.shown.isResting ? "timer" : "dumbbell.fill").foregroundStyle(context.shown.isResting ? Plates.blue : Plates.red)
            }
        }
    }
}

private extension WorkoutActivityAttributes.ContentState {
    var isResting: Bool { restEnd != nil }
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
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(context.shown.exercise).font(.headline).lineLimit(2).minimumScaleFactor(0.85)
                    Text(context.shown.detail).font(.subheadline).opacity(0.7).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 3) {
                    // Uhren beanspruchen sonst Platz für Stunden, auch wenn nur Minuten zu sehen sind.
                    Countdown(state: context.shown, startedAt: context.attributes.startedAt).font(.title.weight(.heavy).width(.expanded)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: context.shown.isResting ? 92 : 126, alignment: .trailing)
                    Text(context.shown.isResting ? "Pause" : "Dauer").font(.caption).opacity(0.7)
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
