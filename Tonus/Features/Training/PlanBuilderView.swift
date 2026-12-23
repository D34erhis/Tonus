import SwiftUI
import TonusCore

/// Wochenplan zusammenstellen: Vorgaben wählen, Vorschlag ansehen, übernehmen.
struct PlanBuilderView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var split: SplitKind
    @State private var muscles: Set<Muscle>
    @State private var profile = UserProfile()
    @State private var isLoaded = false
    @State private var showsMuscles = false
    @State private var showsEquipment = false
    @State private var proposal: TrainingPlan?

    init(muscles: Set<Muscle> = []) {
        _muscles = State(initialValue: muscles)
        _split = State(initialValue: muscles.isEmpty ? .automatic : .custom)
    }

    private var isValid: Bool { split != .custom || !muscles.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.block) {
                    Text("Dein Wochenplan").font(.screenTitle)
                    splitBlock
                    focusBlock
                    Block("Trainingstage") { WeekdayPicker(count: $profile.daysPerWeek, weekdays: $profile.weekdays) }
                    Block("Dauer pro Einheit") { MinutePicker(minutes: $profile.minutesPerSession) }
                    Block("Ausrüstung") {
                        Button { showsEquipment = true } label: { LinkRow(title: EquipmentText.summary(profile.equipment), symbol: "dumbbell") }.buttonStyle(.row)
                    }
                }
                .padding(Space.page)
            }
            .page()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
            .bottomBar {
                if !isValid { Text("Wähle zuerst die Muskeln aus.").font(.footnote).foregroundStyle(Palette.inkSecondary) }
                Button("Plan erstellen") { create() }.buttonStyle(.primary).disabled(!isValid).accessibilityIdentifier("plan.create")
            }
            .navigationDestination(item: $proposal) { plan in
                PlanProposalView(plan: plan, request: PlanRequest(profile: profile, split: split, muscles: muscles, seed: plan.seed ?? 1), done: { dismiss() })
            }
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .sheet(isPresented: $showsMuscles) { MuscleSheet(selection: $muscles, title: split == .custom ? "Muskeln" : "Schwerpunkte") }
            .sheet(isPresented: $showsEquipment) { EquipmentSheet(equipment: $profile.equipment) }
        }
        .onAppear {
            guard !isLoaded else { return }
            profile = app.profile
            isLoaded = true
        }
    }

    private var splitBlock: some View {
        Block("Aufteilung") {
            VStack(spacing: 0) {
                ForEach(SplitKind.allCases) { kind in
                    Button {
                        Haptics.tap()
                        split = kind
                    } label: {
                        HStack(alignment: .center, spacing: 14) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(kind.title).font(.system(.body, weight: split == kind ? .semibold : .regular)).foregroundStyle(Palette.ink)
                                Text(kind.explanation).font(.footnote).foregroundStyle(Palette.inkSecondary).multilineTextAlignment(.leading)
                            }
                            Spacer()
                            SelectionDot(isOn: split == kind)
                        }
                        .padding(.vertical, 11)
                    }
                    .buttonStyle(.row)
                    .accessibilityAddTraits(split == kind ? .isSelected : [])
                    if kind != SplitKind.allCases.last { Hairline() }
                }
            }
        }
    }

    private var focusBlock: some View {
        Block(split == .custom ? "Muskeln" : "Schwerpunkte") {
            Button { showsMuscles = true } label: {
                HStack(spacing: 16) {
                    BodyMapThumbnail(muscles: muscles).frame(height: 120)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(muscles.isEmpty ? (split == .custom ? "Muskeln auswählen" : "Keine Schwerpunkte") : LocalizedStringKey(Muscle.allCases.filter(muscles.contains).summary))
                            .foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                        if split != .custom { Text("Bekommen etwas mehr Sätze.").font(.footnote).foregroundStyle(Palette.inkSecondary) }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(.footnote, weight: .semibold)).foregroundStyle(Palette.inkTertiary)
                }
            }
            .buttonStyle(.row)
        }
    }

    private func create() {
        // Tage, Dauer und Ausrüstung gelten danach auch für künftige Vorschläge.
        app.updateProfile {
            $0.daysPerWeek = profile.daysPerWeek
            $0.weekdays = profile.weekdays
            $0.minutesPerSession = profile.minutesPerSession
            $0.equipment = profile.equipment
        }
        proposal = app.generator.makePlan(PlanRequest(profile: profile, split: split, muscles: muscles, seed: UInt64.random(in: 1 ... 100_000)))
    }
}

struct SelectionDot: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(isOn ? Palette.ink : Palette.line, lineWidth: isOn ? 7 : 1.5)
        }
        .frame(width: 24, height: 24)
        .animation(.snappy(duration: 0.18), value: isOn)
        .accessibilityHidden(true)
    }
}

enum EquipmentText {
    static func summary(_ equipment: Set<Equipment>) -> String {
        if equipment.isEmpty { return Equipment.none.title }
        if equipment.isSuperset(of: Equipment.gym) { return String(localized: "Voll ausgestattetes Studio") }
        return Fmt.list(Equipment.ownable.filter(equipment.contains).map(\.title))
    }
}

/// Tage pro Woche und bevorzugte Wochentage.
struct WeekdayPicker: View {
    @Binding var count: Int
    @Binding var weekdays: [Int]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(1 ..< 8) { day in
                    let isOn = weekdays.contains(day)
                    Button {
                        Haptics.tap()
                        if isOn { if weekdays.count > 1 { weekdays.removeAll { $0 == day } } } else if weekdays.count < 6 { weekdays = (weekdays + [day]).sorted() }
                        count = weekdays.count
                    } label: {
                        Text(DateText.weekday(day)).font(.system(.subheadline, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
                            .background(isOn ? Palette.ink : Palette.control, in: .rect(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(DateText.weekdayName(day))
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            Text(weekdays.count == 6 ? "6 Tage pro Woche. Ein Tag bleibt immer frei." : (weekdays.count == 1 ? "1 Tag pro Woche" : "\(weekdays.count) Tage pro Woche"))
                .font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
        .onAppear { if weekdays.count != count { weekdays = TrainingRules.weekdays(for: count) } }
    }
}

struct MuscleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: Set<Muscle>
    let title: LocalizedStringKey

    var body: some View {
        NavigationStack {
            ScrollView { MuscleSelector(selection: $selection, height: 420).padding(Space.page) }
                .page()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Leeren") { withAnimation(.snappy) { selection = [] } }.disabled(selection.isEmpty) }
                    ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
                }
        }
    }
}

struct EquipmentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var equipment: Set<Equipment>

    var body: some View {
        NavigationStack {
            ScrollView { EquipmentPicker(equipment: $equipment).padding(Space.page) }
                .page()
                .navigationTitle("Ausrüstung")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}

struct EquipmentPicker: View {
    @Binding var equipment: Set<Equipment>

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                Chip(title: String(localized: "Fitnessstudio"), isOn: equipment == Equipment.gym) { equipment = Equipment.gym }
                Chip(title: String(localized: "Zuhause"), isOn: equipment == Equipment.homeBasics) { equipment = Equipment.homeBasics }
                Chip(title: String(localized: "Ohne Geräte"), isOn: equipment.isEmpty) { equipment = [] }
            }
            VStack(spacing: 0) {
                ForEach(Equipment.ownable) { item in
                    Button {
                        Haptics.tap()
                        if equipment.contains(item) { equipment.remove(item) } else { equipment.insert(item) }
                    } label: {
                        HStack {
                            Text(item.title).foregroundStyle(Palette.ink)
                            Spacer()
                            CheckMark(isOn: equipment.contains(item))
                        }
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.row)
                    .accessibilityAddTraits(equipment.contains(item) ? .isSelected : [])
                    if item != Equipment.ownable.last { Hairline() }
                }
            }
        }
    }
}

/// Vorschau des erzeugten Plans vor dem Übernehmen.
private struct PlanProposalView: View {
    @Environment(AppModel.self) private var app
    @State var plan: TrainingPlan
    let request: PlanRequest
    let done: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                Text(plan.name).font(.screenTitle)
                ReasonList(reasons: plan.reasons)
                PlanVolume(plan: plan)
                ForEach(plan.sessions) { session in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(session.name).font(.blockTitle)
                        Text("Etwa \(session.minutes) Minuten").font(.footnote).foregroundStyle(Palette.inkSecondary)
                        SessionExerciseList(session: session)
                    }
                }
            }
            .padding(Space.page)
        }
        .page()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Andere Übungen", systemImage: "arrow.triangle.2.circlepath") {
                    Haptics.tap()
                    var next = request
                    next.seed = (plan.seed ?? 1) + 1
                    withAnimation(.snappy) { plan = app.generator.makePlan(next) }
                }
            }
        }
        .bottomBar {
            Button("Plan verwenden") {
                app.save(plan)
                Haptics.success()
                done()
                app.show(String(localized: "Plan übernommen"))
            }
            .buttonStyle(.primary)
            .accessibilityIdentifier("plan.use")
        }
    }
}

/// Wochenumfang je Muskelgruppe eines Plans, eingeordnet in den Orientierungsbereich.
struct PlanVolume: View {
    @Environment(AppModel.self) private var app
    let plan: TrainingPlan

    var body: some View {
        let sets = weeklySets
        let rules = TrainingRules(app.profile)
        let muscles = Muscle.allCases.filter { (sets[$0] ?? 0) >= 1 }.sorted { (sets[$0] ?? 0) > (sets[$1] ?? 0) }
        if !muscles.isEmpty {
            Block("Sätze pro Woche") {
                MuscleSetsChart(rows: muscles.map { MuscleSetsChart.Row(muscle: $0, sets: sets[$0] ?? 0, range: rules.weeklySets(for: $0)) })
            }
        }
    }

    private var weeklySets: [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for session in plan.sessions {
            for planned in session.exercises {
                guard let exercise = app.library[planned.exerciseID], ![.mobility, .cardio].contains(exercise.type) else { continue }
                for muscle in exercise.primary { result[muscle, default: 0] += Double(planned.sets) }
                for muscle in exercise.secondary { result[muscle, default: 0] += Double(planned.sets) * 0.5 }
            }
        }
        // Die Einheiten laufen reihum; bei weniger Tagen als Einheiten verteilt sich der Umfang.
        let share = Double(min(plan.weekdays.count, max(1, plan.sessions.count))) / Double(max(1, plan.sessions.count))
        return result.mapValues { $0 * share }
    }
}
