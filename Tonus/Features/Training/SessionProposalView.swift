import SwiftUI
import TonusCore

/// Auftrag für eine einzelne Einheit außerhalb des Plans.
struct SessionRequest: Hashable, Identifiable {
    var id = UUID()
    var muscles: Set<Muscle> = []
    var minutes: Int?
    var equipment: Set<Equipment>?
    var limitations: Set<Joint> = []
    var isLighter = false
    var isHarder = false

    init(muscles: Set<Muscle> = []) { self.muscles = muscles }

    init(wish: SessionWish) {
        muscles = wish.muscles.isEmpty && !wish.excluded.isEmpty ? MusclePreset.full.muscles.subtracting(wish.excluded) : wish.muscles
        minutes = wish.minutes
        equipment = wish.equipment
        limitations = wish.limitations
        isLighter = wish.wantsLighter
        isHarder = wish.wantsHarder
    }
}

/// Vorschlag für heute: anpassen, austauschen, starten.
struct SessionProposalView: View {
    @Environment(AppModel.self) private var app
    let request: SessionRequest

    @State private var minutes = 45
    @State private var seed: UInt64 = 1
    @State private var isLighter = false
    @State private var session: PlannedSession?
    @State private var reasons: [String] = []
    @State private var swapping: PlannedExercise?
    @State private var showsReadiness = false

    private var profile: UserProfile {
        var profile = app.profile
        if let equipment = request.equipment { profile.equipment = equipment }
        profile.limitations.formUnion(request.limitations)
        profile.minutesPerSession = minutes
        return profile
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if let session {
                    if session.exercises.isEmpty { FittingTitle(session.name) } else { SessionHeader(session: session) }
                    controls
                    if session.exercises.isEmpty {
                        EmptyHint(title: "Keine passende Übung", text: "Mit dieser Ausrüstung und deinen Einschränkungen gibt es für die Auswahl keine Übung. Wähle weitere Muskeln oder ergänze Ausrüstung im Profil.")
                    } else {
                        SessionExerciseList(session: session, swap: { swapping = $0 }, remove: remove)
                    }
                    if !reasons.isEmpty { ReasonList(reasons: reasons) }
                }
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Andere Übungen", systemImage: "arrow.triangle.2.circlepath") { seed += 1; Haptics.tap(); generate() }
            }
        }
        .bottomBar {
            Button("Training starten", action: start)
                .buttonStyle(.primary)
                .disabled(session?.exercises.isEmpty != false)
                .accessibilityIdentifier("proposal.start")
        }
        .sheet(item: $swapping) { planned in
            if let exercise = app.library[planned.exerciseID] { ExercisePicker(title: "Übung tauschen", alternativesFor: exercise) { swap(planned, $0) } }
        }
        .sheet(isPresented: $showsReadiness) { if let session { ReadinessSheet(session: session, planID: nil) } }
        .onAppear {
            guard session == nil else { return }
            minutes = request.minutes ?? app.profile.minutesPerSession
            isLighter = request.isLighter
            generate(animated: false)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            MinutePicker(minutes: $minutes).onChange(of: minutes) { generate() }
            Toggle("Leichter als sonst", isOn: $isLighter).tint(Palette.green).onChange(of: isLighter) { generate() }
        }
    }

    private func generate(animated: Bool = true) {
        let result = app.generator.makeSession(muscles: request.muscles, profile: profile, minutes: minutes, lighter: isLighter, seed: seed)
        var session = result.session
        if request.isHarder, !isLighter {
            for i in session.exercises.indices where session.exercises[i].sets < TrainingRules(profile).maxSetsPerExercise { session.exercises[i].sets += 1 }
            session.minutes = app.generator.minutes(of: session, profile: profile)
        }
        withAnimation(animated ? .snappy : nil) {
            self.session = session
            reasons = result.reasons
        }
    }

    private func swap(_ planned: PlannedExercise, _ exercise: Exercise) {
        guard let i = session?.exercises.firstIndex(where: { $0.id == planned.id }) else { return }
        session?.exercises[i] = app.generator.replace(planned, with: exercise, profile: profile)
        updateMinutes()
    }

    private func remove(_ planned: PlannedExercise) {
        withAnimation(.snappy) { session?.exercises.removeAll { $0.id == planned.id } }
        updateMinutes()
    }

    private func updateMinutes() {
        guard let current = session else { return }
        session?.minutes = app.generator.minutes(of: current, profile: profile)
    }

    private func start() {
        guard let session else { return }
        if app.active != nil { app.showsWorkout = true } else if app.settings.asksReadiness { showsReadiness = true } else { app.start(session, planID: nil) }
    }
}

struct MinutePicker: View {
    @Binding var minutes: Int
    private static let options = [15, 20, 30, 45, 60, 75, 90]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Set(Self.options + [minutes]).sorted(), id: \.self) { value in
                    Chip(title: "\(value) Min.", isOn: minutes == value) { minutes = value }
                }
            }
            .padding(.horizontal, Space.page)
        }
        .padding(.horizontal, -Space.page)
        .accessibilityLabel("Dauer")
    }
}

/// Name, Muskeln und Umfang einer Einheit.
struct SessionHeader: View {
    let session: PlannedSession

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                FittingTitle(session.name)
                if !session.focus.isEmpty, session.focus.summary != session.name { Text(session.focus.summary).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true) }
            }
            SessionFacts(session: session)
        }
    }
}

/// Umfang als Zahlen, daneben die trainierten Muskeln.
struct SessionFacts: View {
    let session: PlannedSession

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 16) {
                Figure(value: "\(session.minutes) Min.", label: "ungefähr")
                Figure(value: "\(session.exercises.count)", label: session.exercises.count == 1 ? "Übung" : "Übungen")
                Figure(value: "\(session.totalSets)", label: "Sätze")
            }
            if !session.focus.isEmpty { BodyMapThumbnail(muscles: Set(session.focus), sides: session.focus.bestSides, showsFibers: true).frame(height: 205) }
        }
    }
}

struct SessionExerciseList: View {
    @Environment(AppModel.self) private var app
    let session: PlannedSession
    var swap: ((PlannedExercise) -> Void)?
    var remove: ((PlannedExercise) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(session.exercises.enumerated()), id: \.element.id) { i, planned in
                if let exercise = app.library[planned.exerciseID] {
                    if let group = planned.superset, i == 0 || session.exercises[i - 1].superset != group {
                        Label("Im Wechsel", systemImage: "arrow.left.arrow.right").font(.footnote).foregroundStyle(Palette.inkSecondary).padding(.top, 10)
                    }
                    row(planned, exercise)
                    if i < session.exercises.count - 1 { Hairline() }
                }
            }
        }
    }

    private func row(_ planned: PlannedExercise, _ exercise: Exercise) -> some View {
        HStack(spacing: 0) {
            NavigationLink(value: Route.exercise(exercise.id)) {
                HStack(spacing: 14) {
                    ExerciseThumbnail(exercise: exercise).frame(width: 84, height: 72)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise.name).font(.system(.body, weight: .medium)).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                        Text(SetText.plan(planned, exercise: exercise)).font(.subheadline).monospacedDigit().foregroundStyle(Palette.inkSecondary)
                        if let note = planned.note { Text(note).font(.footnote).foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.leading) }
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.row)
            if swap != nil || remove != nil {
                Menu {
                    if let swap { Button("Tauschen", systemImage: "arrow.triangle.2.circlepath") { swap(planned) } }
                    if let remove { Button("Entfernen", systemImage: "trash", role: .destructive) { remove(planned) } }
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(.rect) }
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityLabel("Optionen für \(exercise.name)")
            }
        }
        .padding(.vertical, 6)
    }
}

/// Begründungen des Coaches.
struct ReasonList: View {
    let reasons: [String]

    var body: some View {
        Block("Warum so?") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(reasons, id: \.self) { reason in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle().fill(Palette.ink).frame(width: 5, height: 5).offset(y: -3).accessibilityHidden(true)
                        Text(reason).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline)
                }
            }
        }
    }
}
