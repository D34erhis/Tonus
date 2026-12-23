import SwiftUI
import TonusCore

enum WorkoutEnding { case summary, discard }

/// Alle Übungen des laufenden Trainings: springen, umsortieren, ergänzen, entfernen, beenden.
struct WorkoutListSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let workout: ActiveWorkout
    let end: (WorkoutEnding) -> Void
    @State private var showsPicker = false
    @State private var confirmsEnd = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(workout.log.exercises.enumerated()), id: \.element.id) { i, logged in
                        Button {
                            workout.go(to: i)
                            dismiss()
                        } label: { row(i, logged) }
                        .buttonStyle(.row)
                        .listRowBackground(Palette.surface)
                    }
                    .onMove { workout.move(from: $0, to: $1) }
                    .onDelete { offsets in offsets.sorted(by: >).forEach { workout.removeExercise(at: $0) } }
                }
                Section {
                    Button("Übung hinzufügen", systemImage: "plus") { showsPicker = true }
                    Button("Training beenden", systemImage: "flag.checkered") { if workout.isComplete { end(.summary) } else { confirmsEnd = true } }
                        .accessibilityIdentifier("workout.end")
                        .confirmationDialog("Training beenden?", isPresented: $confirmsEnd, titleVisibility: .visible) {
                            if workout.doneSets > 0 { Button("Beenden und auswerten") { end(.summary) } }
                            Button("Training verwerfen", role: .destructive) { end(.discard) }
                            Button("Weiter trainieren", role: .cancel) {}
                        } message: {
                            Text(unhyphenated: workout.doneSets > 0 ? "Noch offen: \(Count.sets(workout.totalSets - workout.doneSets)). Erledigte Sätze zählen, offene nicht." : "Du hast noch keinen Satz abgeschlossen.")
                        }
                }
                .foregroundStyle(Palette.ink)
                .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .page()
            .navigationTitle(workout.log.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .sheet(isPresented: $showsPicker) { ExercisePicker(title: "Übung hinzufügen") { workout.add($0) } }
        }
    }

    private func row(_ index: Int, _ logged: LoggedExercise) -> some View {
        let exercise = app.library[logged.exerciseID]
        let done = logged.sets.filter(\.isDone).count
        return HStack(spacing: 14) {
            if let exercise { ExerciseThumbnail(exercise: exercise).frame(width: 64, height: 56) }
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise?.name ?? logged.exerciseID).font(.system(.body, weight: index == workout.index ? .semibold : .regular)).foregroundStyle(Palette.ink)
                Text(Count.setsDone(done, of: logged.sets.count)).font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            Spacer()
            CheckMark(isOn: done == logged.sets.count && done > 0)
        }
    }
}
