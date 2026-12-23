import SwiftUI
import TonusCore

/// Entwicklung einer Übung über die Zeit.
struct ExerciseProgressView: View {
    @Environment(AppModel.self) private var app
    let exercise: Exercise
    @State private var metric: ProgressStats.Metric?

    private var metrics: [ProgressStats.Metric] { ProgressStats.metrics(for: exercise) }
    private var shown: ProgressStats.Metric { metric ?? metrics.first ?? .reps }

    var body: some View {
        let points = app.stats.series(shown, exerciseID: exercise.id)
        let records = app.stats.records(for: exercise)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                Text(exercise.name).font(.screenTitle).fixedSize(horizontal: false, vertical: true)
                if points.isEmpty {
                    EmptyHint(title: "Noch keine Daten", text: "Sobald du diese Übung protokollierst, entsteht hier dein Verlauf.")
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        if metrics.count > 1 {
                            Picker("Wert", selection: Binding(get: { shown }, set: { metric = $0 })) { ForEach(metrics) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                        }
                        SeriesChart(points: points) { Self.format($0, shown) }
                    }
                    if let state = app.coach.exercises[exercise.id] { assessment(state) }
                    if !records.isEmpty {
                        Block("Bestleistung") {
                            HStack(alignment: .top) { ForEach(records) { Figure(value: $0.text, label: "\($0.kind.title), \(DateText.short($0.day))") } }
                        }
                    }
                    history
                }
                NavigationLink(value: Route.exercise(exercise.id)) { LinkRow(title: String(localized: "Anleitung ansehen"), symbol: "figure.strengthtraining.traditional") }.buttonStyle(.row)
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    static func format(_ value: Double, _ metric: ProgressStats.Metric) -> String {
        switch metric {
        case .topWeight: Fmt.kg(value)
        case .reps: String(localized: "\(Fmt.number(value, digits: 0)) Wdh.")
        case .volume: Fmt.number(value, digits: 0) + " kg"
        case .duration: value >= 600 ? Fmt.minutes(Int(value) / 60) : Fmt.seconds(Int(value))
        }
    }

    private func assessment(_ state: ExerciseState) -> some View {
        Block("Einschätzung des Coaches") {
            VStack(alignment: .leading, spacing: 10) {
                if let trend = state.weeklyTrend {
                    let percent = trend * 100
                    Text(percent > 0.3 ? "Du wirst hier stärker, zuletzt um etwa \(Fmt.number(percent)) % pro Woche." : (percent < -0.3 ? "Zuletzt ging es etwas zurück. Das passiert bei Stress, wenig Schlaf oder nach Pausen." : "Du hältst dein Niveau. Neue Reize oder etwas mehr Schlaf bringen oft wieder Bewegung hinein."))
                } else {
                    Text("Für einen Trend braucht der Coach mindestens vier Einheiten über zwei Wochen.")
                }
                Text("Berechnet aus deinen besten Sätzen und der angegebenen Reserve.").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
        }
    }

    private var history: some View {
        let list = app.workouts.reversed().filter { workout in workout.exercises.contains { $0.exerciseID == exercise.id && !$0.workSets.isEmpty } }.prefix(12)
        return Block("Letzte Einheiten") {
            VStack(spacing: 0) {
                ForEach(Array(list)) { workout in
                    let sets = workout.exercises.filter { $0.exerciseID == exercise.id }.flatMap(\.workSets)
                    NavigationLink(value: Route.workout(workout.id)) {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text(DateText.short(workout.day)).foregroundStyle(Palette.inkSecondary).frame(width: 74, alignment: .leading)
                            Text(sets.map { SetText.target($0, exercise: exercise) }.joined(separator: ", ")).monospacedDigit().foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .font(.subheadline)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.row)
                    if workout.id != list.last?.id { Hairline() }
                }
            }
        }
    }
}
