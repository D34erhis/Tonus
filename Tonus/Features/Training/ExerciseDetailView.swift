import SwiftUI
import TonusCore

struct ExerciseDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise

    var body: some View {
        NavigationStack {
            ExerciseDetailView(exercise: exercise)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
                .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
    }
}

/// Alles zu einer Übung: Bewegung, Muskeln, Anleitung, Fehler, Alternativen und eigener Verlauf.
struct ExerciseDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise

    @State private var isPlaying = true
    @State private var showsEditor = false
    @State private var confirmsDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.block) {
                figure
                overview
                if !exercise.steps.isEmpty { steps }
                if !exercise.mistakes.isEmpty { mistakes }
                if !exercise.safety.isEmpty { safety }
                history
                variations
                exclusion
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, 40)
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { app.toggleFavorite(exercise); Haptics.tap() } label: { Image(systemName: app.isFavorite(exercise) ? "star.fill" : "star") }
                    .accessibilityLabel(app.isFavorite(exercise) ? "Aus Favoriten entfernen" : "Zu Favoriten")
            }
            if exercise.isCustom == true {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Bearbeiten", systemImage: "pencil") { showsEditor = true }
                        Button("Löschen", systemImage: "trash", role: .destructive) { confirmsDelete = true }
                    } label: { Image(systemName: "ellipsis") }
                    .accessibilityLabel("Mehr")
                }
            }
        }
        .sheet(isPresented: $showsEditor) { ExerciseEditor(exercise: exercise) }
        .alert("Eigene Übung löschen?", isPresented: $confirmsDelete) {
            Button("Löschen", role: .destructive) { app.deleteCustom(exercise); dismiss() }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text(unhyphenated: "Protokollierte Sätze bleiben gespeichert, die Übung verschwindet aber aus Auswertungen.") }
    }

    private var figure: some View {
        VStack(spacing: 6) {
            ExerciseFigureView(exercise: exercise, isPlaying: isPlaying)
                .frame(height: 280)
                .overlay(alignment: .bottomTrailing) {
                    Button { isPlaying.toggle() } label: {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill").frame(width: 44, height: 44).background(Palette.control, in: .circle)
                    }
                    .foregroundStyle(Palette.ink)
                    .accessibilityLabel(isPlaying ? "Bewegung anhalten" : "Bewegung abspielen")
                }
            Text("Zum Drehen seitlich ziehen").font(.footnote).foregroundStyle(Palette.inkTertiary)
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                FittingTitle(exercise.name)
                if !exercise.summary.isEmpty { Text(exercise.summary).foregroundStyle(Palette.inkSecondary) }
            }
            HStack(alignment: .center, spacing: 18) {
                BodyMapThumbnail(muscles: Set(exercise.primary), secondary: Set(exercise.secondary), sides: exercise.allMuscles.bestSides, showsFibers: true).frame(height: 210)
                VStack(alignment: .leading, spacing: 12) {
                    fact("Hauptmuskeln", exercise.primary.summary)
                    if !exercise.secondary.isEmpty { fact("Hilfsmuskeln", exercise.secondary.summary) }
                    fact("Ausrüstung", exercise.equipmentTitle)
                    fact("Schwierigkeit", exercise.difficulty.title)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func fact(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.footnote).foregroundStyle(Palette.inkSecondary)
            Text(value).font(.system(.subheadline, weight: .medium)).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var steps: some View {
        Block("So geht’s") {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(exercise.steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text("\(i + 1)").font(.figureSmall).foregroundStyle(Palette.inkSecondary).frame(width: 20, alignment: .leading)
                        Text(step).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if !exercise.cue.isEmpty { hint("scope", exercise.cue) }
                if !exercise.breathing.isEmpty { hint("wind", exercise.breathing) }
                if let setup = BodySizeAdvice.setup(for: exercise, profile: app.profile) { hint("ruler", setup) }
            }
        }
    }

    private func hint(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol).foregroundStyle(Palette.inkSecondary).frame(width: 20, alignment: .leading).accessibilityHidden(true)
            Text(text).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var mistakes: some View {
        Block("Häufige Fehler") {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(exercise.mistakes, id: \.self) { mistake in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mistake.error).font(.system(.body, weight: .medium))
                        Text(mistake.fix).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var safety: some View {
        Block("Sicherheit") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(exercise.safety, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) }
                if app.profile.isMinor, exercise.youth != .good {
                    Text(unhyphenated: "Unter 18: leichtes Gewicht, saubere Technik und am besten jemand dabei, der die Übung gut kennt.").foregroundStyle(Palette.inkSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var history: some View {
        let records = app.stats.records(for: exercise)
        if let state = app.coach.exercises[exercise.id], state.sessions > 0 {
            Block("Dein Verlauf") {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        Figure(value: "\(state.sessions)", label: state.sessions == 1 ? "Einheit" : "Einheiten")
                        ForEach(records) { Figure(value: $0.text, label: LocalizedStringKey($0.kind.title)) }
                    }
                    NavigationLink(value: Route.exerciseProgress(exercise.id)) { LinkRow(title: String(localized: "Verlauf ansehen")) }.buttonStyle(.row)
                }
            }
        }
    }

    @ViewBuilder
    private var variations: some View {
        let easier = exercise.easier.flatMap { app.library[$0] }, harder = exercise.harder.flatMap { app.library[$0] }
        if easier != nil || harder != nil {
            Block("Stufen") {
                VStack(alignment: .leading, spacing: 0) {
                    if let easier { variation(easier, "Leichter") }
                    if easier != nil, harder != nil { Hairline() }
                    if let harder { variation(harder, "Schwerer") }
                }
            }
        }
        let others = app.library.alternatives(for: exercise, profile: app.profile, limit: 7).filter { $0.id != easier?.id && $0.id != harder?.id }.prefix(5)
        if !others.isEmpty {
            Block("Alternativen mit deiner Ausrüstung") {
                VStack(spacing: 0) {
                    ForEach(others) { other in
                        NavigationLink(value: Route.exercise(other.id)) { ExerciseRow(exercise: other) }.buttonStyle(.row)
                        if other.id != others.last?.id { Hairline() }
                    }
                }
            }
        }
    }

    private func variation(_ other: Exercise, _ label: LocalizedStringKey) -> some View {
        NavigationLink(value: Route.exercise(other.id)) {
            VStack(alignment: .leading, spacing: 0) {
                Text(label).font(.footnote).foregroundStyle(Palette.inkSecondary).padding(.top, 6)
                ExerciseRow(exercise: other)
            }
        }
        .buttonStyle(.row)
    }

    private var exclusion: some View {
        Toggle(isOn: Binding(get: { app.profile.avoidedExercises.contains(exercise.id) }, set: { app.setAvoided(exercise, $0) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nicht mehr vorschlagen")
                Text(unhyphenated: "Der Coach plant diese Übung dann nicht mehr ein.").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
        }
        .tint(Palette.green)
    }
}
