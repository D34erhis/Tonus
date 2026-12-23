import SwiftUI
import TonusCore

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var phase
    @State private var lock = AppLock()
    @State private var overlay = OverlayPresenter()

    var body: some View {
        @Bindable var app = app
        Group {
            if lock.hidesContent { Palette.background.ignoresSafeArea() } else if app.settings.onboardingDone { tabs(selection: $app.tab) } else { OnboardingView() }
        }
        .tint(Palette.ink)
        .animation(.easeInOut(duration: 0.3), value: app.settings.onboardingDone)
        .fullScreenCover(isPresented: $app.showsWorkout) { if let active = app.active { WorkoutView(workout: active).tint(Palette.ink) } }
        .preferredColorScheme(app.settings.appearance.scheme)
        .onChange(of: phase, initial: true) { _, new in phaseChanged(new) }
        .task { await app.nutrition.prepareCatalog() }
        #if canImport(ObjectiveC)
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { Keyboard.selectNumber(in: $0.object) }
        #endif
    }

    private func tabs(selection: Binding<AppTab>) -> some View {
        TabView(selection: selection) {
            TodayView().workoutBar(app).tabItem { Label("Heute", systemImage: "sun.max") }.tag(AppTab.today)
            TrainingView().workoutBar(app).tabItem { Label("Training", systemImage: "dumbbell") }.tag(AppTab.training)
            NutritionView().workoutBar(app).tabItem { Label("Ernährung", systemImage: "fork.knife") }.tag(AppTab.nutrition)
            ProgressOverview().workoutBar(app).tabItem { Label("Fortschritt", systemImage: "chart.line.uptrend.xyaxis") }.tag(AppTab.progress)
        }
    }

    private func phaseChanged(_ phase: ScenePhase) {
        lock.phaseChanged(phase, isEnabled: app.local.appLock, scheme: app.settings.appearance.scheme)
        switch phase {
        case .active:
            overlay.install(for: app)
            app.refresh()
            app.active?.becameActive()
            Task { await app.syncNow(silently: true) }
        case .background: Task { await app.syncNow(silently: true) }
        default: break
        }
    }
}

extension Appearance {
    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

// MARK: Laufendes Training

private extension View {
    /// Leiste über den Reitern, solange ein Training läuft.
    func workoutBar(_ app: AppModel) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if let active = app.active { WorkoutBar(workout: active) { app.showsWorkout = true } }
        }
    }
}

private struct WorkoutBar: View {
    let workout: ActiveWorkout
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "dumbbell.fill").foregroundStyle(Palette.red)
                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.currentExercise?.name ?? workout.log.title).font(.system(.subheadline, weight: .semibold)).lineLimit(1)
                    Text(Count.setsDone(workout.doneSets, of: workout.totalSets)).font(.footnote).foregroundStyle(Palette.inkSecondary)
                }
                Spacer()
                if let rest = workout.rest, rest.end > Date() {
                    Text(timerInterval: rest.start ... rest.end, countsDown: true).font(.figureSmall.monospacedDigit()).foregroundStyle(Palette.blue).multilineTextAlignment(.trailing).frame(width: 64, alignment: .trailing)
                } else {
                    Text(workout.log.startedAt, style: .timer).font(.figureSmall.monospacedDigit()).multilineTextAlignment(.trailing).frame(width: 84, alignment: .trailing)
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .background(Palette.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Palette.line, lineWidth: 0.5))
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Öffnet das laufende Training")
        .accessibilityIdentifier("workout.bar")
    }
}
