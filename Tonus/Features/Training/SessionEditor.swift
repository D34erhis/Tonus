import SwiftUI
import TonusCore

/// Einheit eines Plans von Hand anpassen.
struct SessionEditor: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let plan: TrainingPlan
    @State var session: PlannedSession

    @State private var showsPicker = false
    @State private var swapping: PlannedExercise?

    var body: some View {
        NavigationStack {
            List {
                Section("Name") { TextField("Name", text: $session.name) }.listRowBackground(Palette.surface)
                Section {
                    ForEach($session.exercises) { $planned in
                        DisclosureGroup {
                            PlannedExerciseEditor(planned: $planned, exercise: app.library[planned.exerciseID])
                            Button("Tauschen", systemImage: "arrow.triangle.2.circlepath") { swapping = planned }.foregroundStyle(Palette.ink)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.library[planned.exerciseID]?.name ?? planned.exerciseID)
                                Text(SetText.plan(planned, exercise: app.library[planned.exerciseID])).font(.footnote).foregroundStyle(Palette.inkSecondary)
                            }
                        }
                    }
                    .onMove { session.exercises.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { session.exercises.remove(atOffsets: $0) }
                    Button("Übung hinzufügen", systemImage: "plus") { showsPicker = true }.foregroundStyle(Palette.ink)
                } header: { Text("Übungen") } footer: { SectionNote("Etwa \(app.generator.minutes(of: session, profile: app.profile)) Minuten") }
                    .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .page()
            .tint(Palette.ink)
            .navigationTitle("Einheit bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Sichern", action: save).disabled(session.exercises.isEmpty) }
            }
            .sheet(isPresented: $showsPicker) {
                ExercisePicker(title: "Übung hinzufügen") { session.exercises.append(app.generator.plannedExercise($0, profile: app.profile)) }
            }
            .sheet(item: $swapping) { planned in
                if let exercise = app.library[planned.exerciseID] {
                    ExercisePicker(title: "Übung tauschen", alternativesFor: exercise) { new in
                        guard let i = session.exercises.firstIndex(where: { $0.id == planned.id }) else { return }
                        session.exercises[i] = app.generator.replace(planned, with: new, profile: app.profile)
                    }
                }
            }
        }
    }

    private func save() {
        var plan = plan
        var session = session
        session.name = session.name.trimmingCharacters(in: .whitespaces).isEmpty ? String(localized: "Einheit") : session.name
        let rules = TrainingRules(app.profile)
        session.exercises = session.exercises.map { planned in app.library[planned.exerciseID].map { rules.limited(planned, for: $0) } ?? planned }
        session.minutes = app.generator.minutes(of: session, profile: app.profile)
        session.focus = Muscle.allCases.filter(Set(session.exercises.compactMap { app.library[$0.exerciseID] }.flatMap(\.primary)).contains)
        if let i = plan.sessions.firstIndex(where: { $0.id == session.id }) { plan.sessions[i] = session }
        app.save(plan)
        dismiss()
    }
}

private struct PlannedExerciseEditor: View {
    @Environment(AppModel.self) private var app
    @Binding var planned: PlannedExercise
    let exercise: Exercise?

    private var unit: String {
        switch exercise?.tracking {
        case .minutes: String(localized: "Minuten")
        case .duration, .weightDuration: String(localized: "Sekunden")
        default: String(localized: "Wiederholungen")
        }
    }

    private var step: Int { exercise?.tracking.usesTime == true && exercise?.tracking != .minutes ? 5 : 1 }

    var body: some View {
        // Kleinste und größte erlaubte Werte; unter 18 enger als sonst.
        let widest = PlannedExercise(exerciseID: planned.exerciseID, sets: 10, low: 1, high: 1, rest: 0, reserve: 0)
        let limit = exercise.map { TrainingRules(app.profile).limited(widest, for: $0) } ?? widest
        Stepper(Count.sets(planned.sets), value: $planned.sets, in: 1 ... limit.sets)
        Stepper("Ab \(planned.low) \(unit)", value: Binding(get: { planned.low }, set: { planned.low = $0; planned.high = max(planned.high, $0) }), in: limit.low ... 300, step: step)
        Stepper("Bis \(planned.high) \(unit)", value: Binding(get: { planned.high }, set: { planned.high = $0; planned.low = min(planned.low, $0) }), in: limit.low ... 300, step: step)
        Stepper("Pause \(Fmt.seconds(planned.rest))", value: $planned.rest, in: 0 ... 300, step: 15)
        if exercise?.tracking.usesReps == true { Stepper("\(planned.reserve) in Reserve", value: $planned.reserve, in: limit.reserve ... 5) }
    }
}
