import SwiftUI
import TonusCore

struct WorkoutRow: View {
    let workout: WorkoutLog

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text("\(workout.day.value % 100)").font(.figureMedium)
                Text(DateText.shortWeekday(workout.day)).font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            .frame(width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.title).font(.system(.body, weight: .medium)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(Fmt.minutes(workout.minutes) + ", " + Count.sets(workout.workSetCount)).font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(.footnote, weight: .semibold)).foregroundStyle(Palette.inkTertiary)
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Alle Trainings nach Monaten.
struct WorkoutHistoryView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let months = Dictionary(grouping: app.workouts.reversed()) { $0.day.value / 100 }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.block) {
                if months.isEmpty { EmptyHint(title: "Noch keine Trainings", text: "Nach deiner ersten Einheit findest du hier jeden Satz wieder.") }
                ForEach(months.keys.sorted(by: >), id: \.self) { month in
                    let list = months[month] ?? []
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Self.title(month)).font(.blockTitle)
                        VStack(spacing: 0) {
                            ForEach(list) { workout in
                                NavigationLink(value: Route.workout(workout.id)) { WorkoutRow(workout: workout) }.buttonStyle(.row)
                                if workout.id != list.last?.id { Hairline() }
                            }
                        }
                    }
                }
            }
            .padding(Space.page)
        }
        .page()
        .navigationTitle("Protokoll")
        .navigationBarTitleDisplayMode(.inline)
    }

    private static let format: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    static func title(_ month: Int) -> String { format.string(from: DayKey(value: month * 100 + 1).date()) }
}

/// Ein abgeschlossenes Training mit allen Sätzen.
struct WorkoutDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let workoutID: UUID
    @State private var confirmsDelete = false
    @State private var heartRate: Double?
    @State private var showsNote = false

    private var workout: WorkoutLog? { app.workouts.first { $0.id == workoutID } }

    var body: some View {
        ScrollView {
            if let workout {
                VStack(alignment: .leading, spacing: Space.block) {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 4) {
                            FittingTitle(workout.title)
                            Text("\(DateText.long(workout.day)), \(DateText.time(workout.startedAt)) Uhr").foregroundStyle(Palette.inkSecondary)
                        }
                        HStack(alignment: .top) {
                            Figure(value: Fmt.minutes(workout.minutes), label: "Dauer")
                            Figure(value: "\(workout.workSetCount)", label: "Arbeitssätze")
                            if workout.volume > 0 { Figure(value: Fmt.number(workout.volume, digits: 0) + " kg", label: "Bewegte Last") }
                        }
                        if heartRate != nil || workout.perceivedEffort != nil {
                            HStack(alignment: .top) {
                                if let effort = workout.perceivedEffort { Figure(value: "\(effort) von 10", label: "Anstrengung") }
                                if let heartRate { Figure(value: "\(Int(heartRate.rounded()))", label: "Puls im Schnitt") }
                            }
                        }
                    }
                    ForEach(workout.exercises) { logged in exercise(logged) }
                    WorkedMuscles(workout: workout)
                    if let note = workout.note { Block("Notiz") { Text(note) } }
                }
                .padding(Space.page)
            }
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Notiz bearbeiten", systemImage: "square.and.pencil") { showsNote = true }
                    Button("Erneut trainieren", systemImage: "arrow.clockwise", action: repeatWorkout)
                    Button("Training löschen", systemImage: "trash", role: .destructive) { confirmsDelete = true }
                } label: { Image(systemName: "ellipsis") }
                .accessibilityLabel("Mehr")
            }
        }
        .alert("Training löschen?", isPresented: $confirmsDelete) {
            Button("Löschen", role: .destructive) {
                if let workout { app.delete(workout) }
                dismiss()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text(unhyphenated: "Der Coach rechnet danach ohne dieses Training weiter.") }
        .sheet(isPresented: $showsNote) {
            NoteSheet(text: workout?.note ?? "") { text in
                guard var copy = workout else { return }
                copy.note = text.isEmpty ? nil : text
                app.update(copy)
            }
        }
        .task {
            guard app.local.healthConnected, let workout, let end = workout.endedAt else { return }
            heartRate = await app.health.heartRate(from: workout.startedAt, to: end)
        }
    }

    @ViewBuilder
    private func exercise(_ logged: LoggedExercise) -> some View {
        let exercise = app.library[logged.exerciseID]
        VStack(alignment: .leading, spacing: 8) {
            if let exercise {
                NavigationLink(value: Route.exercise(exercise.id)) {
                    HStack {
                        Text(exercise.name).font(.system(.body, weight: .semibold)).foregroundStyle(Palette.ink)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(.footnote, weight: .semibold)).foregroundStyle(Palette.inkTertiary)
                    }
                }
                .buttonStyle(.row)
            } else {
                Text("Gelöschte Übung").font(.system(.body, weight: .semibold))
            }
            ForEach(Array(logged.sets.enumerated()), id: \.element.id) { i, set in
                HStack {
                    Text(set.kind == .warmup ? "A" : "\(logged.sets[...i].filter { $0.kind == .work }.count)").font(.system(.subheadline, weight: .semibold)).foregroundStyle(Palette.inkSecondary).frame(width: 24, alignment: .leading)
                    if let exercise { Text(SetText.target(set, exercise: exercise)).monospacedDigit() }
                    Spacer()
                    if let reserve = set.reserve { Text("\(reserve) in Reserve").font(.footnote).foregroundStyle(Palette.inkSecondary) }
                }
            }
            if let note = logged.note { Text(note).font(.footnote).foregroundStyle(Palette.inkSecondary) }
        }
    }

    /// Startet dieselbe Einheit noch einmal, mit aktuellen Vorschlägen.
    private func repeatWorkout() {
        guard let workout else { return }
        let planned = workout.exercises.compactMap { logged -> PlannedExercise? in
            guard let exercise = app.library[logged.exerciseID] else { return nil }
            var target = logged.target ?? app.generator.plannedExercise(exercise, profile: app.profile)
            target.id = UUID()
            target.sets = max(1, logged.workSets.count)
            return target
        }
        guard !planned.isEmpty else { return }
        var session = PlannedSession(name: workout.title, focus: Muscle.allCases.filter(Set(planned.compactMap { app.library[$0.exerciseID] }.flatMap(\.primary)).contains), exercises: planned, minutes: 0)
        session.minutes = app.generator.minutes(of: session, profile: app.profile)
        app.start(session, planID: nil)
    }
}
