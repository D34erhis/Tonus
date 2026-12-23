import SwiftUI
import TonusCore

/// Einführung in wenigen Schritten. Jede Angabe ist freiwillig und später änderbar.
struct OnboardingView: View {
    enum Step: Int, CaseIterable { case welcome, body, level, style, schedule, equipment, limits, plan }

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = Step.welcome
    @State private var profile = UserProfile()
    @State private var plan: TrainingPlan?
    @State private var isForward = true

    var body: some View {
        VStack(spacing: 0) {
            if step != .welcome { header }
            ScrollView {
                content
                    .padding(Space.page)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(step)
            .scrollDismissesKeyboard(.interactively)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: isForward ? .trailing : .leading), removal: .move(edge: isForward ? .leading : .trailing)))
        }
        // Erst beschneiden, dann den Hintergrund legen, sonst fehlt er hinter der Statusleiste.
        .clipped()
        .page()
        .bottomBar { buttons }
        .onAppear { profile = app.profile }
    }

    /// Mit jedem Schritt kommt eine Scheibe auf die Stange.
    private var header: some View {
        HStack(spacing: 16) {
            Button { go(-1) } label: { Image(systemName: "chevron.left").fontWeight(.semibold).frame(width: 44, height: 44) }
                .foregroundStyle(Palette.ink)
                .accessibilityLabel("Zurück")
            LoadedBar(plates: Self.plates.prefix(step.rawValue).map { $0 }, capacity: Double(Self.plates.count) * 1.6)
                .frame(height: 40)
                .accessibilityElement()
                .accessibilityLabel("Schritt \(step.rawValue) von \(Step.allCases.count - 1)")
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    private static let plates: [Plate] = [
        Plate(id: "1", color: Palette.red, thickness: 1.6, height: 1), Plate(id: "2", color: Palette.blue, thickness: 1.5, height: 1),
        Plate(id: "3", color: Palette.yellow, thickness: 1.4, height: 0.94), Plate(id: "4", color: Palette.green, thickness: 1.3, height: 0.88),
        Plate(id: "5", color: Palette.gearLight, thickness: 1.1, height: 0.66), Plate(id: "6", color: Palette.gear, thickness: 1, height: 0.54),
        Plate(id: "7", color: Palette.gearDark, thickness: 0.8, height: 0.44),
    ]

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcome
        case .body: page("Über dich", "So passt der Coach Belastung und Hinweise an dich an.") { BodyDataForm(profile: $profile) }
        case .level: page("Wie erfahren bist du?", nil) { LevelForm(profile: $profile) }
        case .style: page("Was trainierst du gern?", nil) { StyleForm(profile: $profile) }
        case .schedule: page("Wann hast du Zeit?", nil) { ScheduleForm(profile: $profile) }
        case .equipment: page("Was hast du zur Verfügung?", "Es kommen nur Übungen infrage, die du damit machen kannst.") { EquipmentPicker(equipment: $profile.equipment) }
        case .limits: page("Worauf sollen wir achten?", nil) { LimitationsForm(profile: $profile) }
        case .plan: planPage
        }
    }

    private func page<Content: View>(_ title: LocalizedStringKey, _ text: String.LocalizationValue?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.screenTitle).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if let text { Text(unhyphenated: text).foregroundStyle(Palette.inkSecondary) }
            }
            content()
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 28) {
            if let squat = app.library["squat_back_barbell"] ?? app.library.all.first(where: { $0.pattern == .squat && $0.allEquipment.contains(.barbell) }) {
                ExerciseFigureView(exercise: squat).frame(height: 380)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Training, das mit dir mitwächst").font(.screenTitle).fixedSize(horizontal: false, vertical: true)
                Text(unhyphenated: "Tonus plant deine Einheiten, lernt aus jedem Satz und hält fest, was du isst. Ohne Konto, ohne Werbung, ohne Abo. Deine Daten bleiben auf dem iPhone.")
                    .foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var planPage: some View {
        if let plan {
            page("Dein erster Plan", "Du kannst alles jederzeit ändern.") {
                VStack(alignment: .leading, spacing: Space.block) {
                    VStack(spacing: 0) {
                        ForEach(plan.sessions) { session in
                            OnboardingSessionRow(session: session)
                            if session.id != plan.sessions.last?.id { Hairline() }
                        }
                    }
                    ReasonList(reasons: plan.reasons)
                }
            }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        switch step {
        case .welcome:
            Button("Los geht’s") { go(1) }.buttonStyle(.primary).accessibilityIdentifier("onboarding.next")
            Button("Ohne Angaben starten") { finish(with: nil) }.font(.system(.body, weight: .medium)).foregroundStyle(Palette.inkSecondary).frame(minHeight: 44).accessibilityIdentifier("onboarding.skip")
        case .plan:
            Button("Mit diesem Plan starten") { finish(with: plan) }.buttonStyle(.primary).accessibilityIdentifier("onboarding.finish")
            Button("Ohne Plan starten") { finish(with: nil) }.font(.system(.body, weight: .medium)).foregroundStyle(Palette.inkSecondary).frame(minHeight: 44)
        default:
            Button("Weiter") { go(1) }.buttonStyle(.primary).accessibilityIdentifier("onboarding.next")
        }
    }

    private func go(_ direction: Int) {
        guard let next = Step(rawValue: step.rawValue + direction) else { return }
        Keyboard.dismiss()
        if next == .plan { plan = app.generator.makePlan(PlanRequest(profile: profile, seed: UInt64.random(in: 1 ... 100_000))) }
        if direction > 0 { Haptics.plate() } else { Haptics.tap() }
        isForward = direction > 0
        withAnimation(.snappy(duration: 0.35)) { step = next }
    }

    private func finish(with plan: TrainingPlan?) {
        app.updateProfile { $0 = profile }
        if let plan { app.save(plan) }
        Haptics.success()
        app.updateSettings { $0.onboardingDone = true }
    }
}

private struct OnboardingSessionRow: View {
    @Environment(AppModel.self) private var app
    let session: PlannedSession

    var body: some View {
        HStack(spacing: 14) {
            BodyMapThumbnail(muscles: Set(session.focus)).frame(width: 84, height: 88)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.name).font(.system(.body, weight: .semibold))
                Text(session.exercises.compactMap { app.library[$0.exerciseID]?.name }.joined(separator: ", ")).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(3)
                Text("Etwa \(session.minutes) Minuten").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}
