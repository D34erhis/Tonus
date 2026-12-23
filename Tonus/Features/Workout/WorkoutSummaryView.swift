import SwiftUI
import TonusCore

/// Auswertung direkt nach dem Training, samt dem, was der Coach daraus lernt.
struct WorkoutSummaryView: View {
    @Environment(AppModel.self) private var app
    let workout: ActiveWorkout

    @State private var effort = 6.0
    @State private var ratedEffort = false
    @State private var note = ""
    @State private var result: WorkoutLog?

    var body: some View {
        ScrollView {
            if let result {
                VStack(alignment: .leading, spacing: Space.block) {
                    header(result)
                    effortBlock
                    records(result)
                    WorkedMuscles(workout: result)
                    outlook(result)
                    Block("Notiz") {
                        TextField("Was willst du dir merken?", text: $note, axis: .vertical).lineLimit(2 ... 6)
                            .padding(14).background(Palette.control, in: .rect(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(Space.page)
            }
        }
        .page()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .bottomBar {
            Button("Training sichern", action: save).buttonStyle(.primary).accessibilityIdentifier("summary.save")
        }
        .onAppear { result = workout.finished(effort: nil, note: nil, end: workout.suggestedEnd) }
    }

    private func save() {
        let log = workout.finished(effort: ratedEffort ? Int(effort) : nil, note: note.trimmingCharacters(in: .whitespacesAndNewlines), end: result?.endedAt ?? Date())
        workout.stopTimers()
        Haptics.success()
        app.finish(log)
        app.tab = .today
        app.showsWorkout = false
        app.show(String(localized: "Training gesichert"))
    }

    private func header(_ log: WorkoutLog) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Geschafft").font(.screenTitle)
                Text(log.title).foregroundStyle(Palette.inkSecondary)
            }
            HStack(alignment: .top) {
                Figure(value: Fmt.minutes(log.minutes), label: "Dauer")
                Figure(value: "\(log.workSetCount)", label: "Arbeitssätze")
                if log.volume > 0 { Figure(value: Fmt.number(log.volume, digits: 0) + " kg", label: "Bewegte Last") }
            }
        }
    }

    private var effortBlock: some View {
        Block("Anstrengung", accessory: { Text(ratedEffort ? effortText : "Freiwillig") }) {
            VStack(spacing: 4) {
                Slider(value: $effort, in: 1 ... 10, step: 1) { editing in if editing { ratedEffort = true } }
                    .tint(Palette.red)
                    .accessibilityLabel("Anstrengung")
                    .accessibilityValue(effortText)
                HStack {
                    Text("sehr leicht")
                    Spacer()
                    Text("maximal")
                }
                .font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
        }
    }

    private var effortText: String { "\(Int(effort)) von 10" }

    @ViewBuilder
    private func records(_ log: WorkoutLog) -> some View {
        let new = app.stats.newRecords(in: log)
        if !new.isEmpty {
            Block("Neue Bestleistung") {
                VStack(spacing: 0) {
                    ForEach(new) { record in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.library[record.exerciseID]?.name ?? record.exerciseID)
                                Text(record.kind.title).font(.footnote).foregroundStyle(Palette.inkSecondary)
                            }
                            Spacer()
                            Text(record.text).font(.figureSmall)
                        }
                        .padding(.vertical, 10)
                        if record.id != new.last?.id { Hairline() }
                    }
                }
            }
        }
    }

    /// Vorschläge für die nächste Einheit, berechnet mit dem gerade beendeten Training.
    @ViewBuilder
    private func outlook(_ log: WorkoutLog) -> some View {
        let model = CoachModel(workouts: app.workouts + [log], library: app.library, profile: app.profile)
        let items = log.exercises.compactMap { logged -> (Exercise, LoadAdvice)? in
            guard let exercise = app.library[logged.exerciseID], exercise.type != .mobility, let target = logged.target, let state = model.exercises[exercise.id] else { return nil }
            return (exercise, app.advisor.advice(for: exercise, target: target, state: state, on: log.day.adding(days: 3)))
        }
        if !items.isEmpty {
            Block("Beim nächsten Mal") {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(items, id: \.0.id) { exercise, advice in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(exercise.name).font(.system(.body, weight: .medium))
                                Spacer()
                                if let weight = advice.weight { Text(Fmt.kg(weight)).font(.figureSmall) }
                            }
                            AdviceLine(change: advice.change, text: advice.reason)
                        }
                    }
                }
            }
        }
    }
}

/// Welche Muskeln ein Training beansprucht hat.
struct WorkedMuscles: View {
    @Environment(AppModel.self) private var app
    let workout: WorkoutLog

    var body: some View {
        let exercises = workout.exercises.filter { !$0.workSets.isEmpty }.compactMap { app.library[$0.exerciseID] }
        let primary = Set(exercises.flatMap(\.primary)), secondary = Set(exercises.flatMap(\.secondary)).subtracting(primary)
        Block("Trainierte Muskeln") {
            HStack(alignment: .center, spacing: 18) {
                BodyMapThumbnail(muscles: primary, secondary: secondary).frame(height: 190)
                VStack(alignment: .leading, spacing: 10) {
                    legend(Palette.red, "Hauptsächlich", Muscle.allCases.filter(primary.contains).summary)
                    if !secondary.isEmpty { legend(Palette.redSoft, "Unterstützend", Muscle.allCases.filter(secondary.contains).summary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func legend(_ color: Color, _ title: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 9, height: 9)
                Text(title).font(.system(.footnote, weight: .semibold))
            }
            Text(text).font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
