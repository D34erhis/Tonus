import SwiftUI
import TonusCore

/// Gespeicherter Plan mit allen Einheiten.
struct PlanView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let planID: UUID

    @State private var renames = false
    @State private var name = ""
    @State private var confirmsDelete = false
    @State private var showsBuilder = false

    private var plan: TrainingPlan? { app.plans.first { $0.id == planID } }

    var body: some View {
        ScrollView {
            if let plan {
                VStack(alignment: .leading, spacing: Space.block) {
                    VStack(alignment: .leading, spacing: 6) {
                        FittingTitle(plan.name)
                        Text("\(plan.weekdays.map(DateText.weekday).joined(separator: ", ")), erstellt am \(DateText.year(plan.createdOn))").foregroundStyle(Palette.inkSecondary)
                    }
                    if !plan.isActive {
                        Button("Diesen Plan verwenden") {
                            var copy = plan
                            copy.isActive = true
                            app.save(copy)
                            Haptics.success()
                        }
                        .buttonStyle(.primary)
                    }
                    sessions(plan)
                    PlanVolume(plan: plan)
                    if !plan.reasons.isEmpty { ReasonList(reasons: plan.reasons) }
                }
                .padding(Space.page)
            } else {
                EmptyHint(title: "Plan nicht gefunden", text: "Er wurde vielleicht auf einem anderen Gerät gelöscht.").padding(Space.page)
            }
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Umbenennen", systemImage: "pencil") { name = plan?.name ?? ""; renames = true }
                    Button("Neuen Plan erstellen", systemImage: "wand.and.rays") { showsBuilder = true }
                    Button("Plan löschen", systemImage: "trash", role: .destructive) { confirmsDelete = true }
                } label: { Image(systemName: "ellipsis") }
                .accessibilityLabel("Plan verwalten")
            }
        }
        .alert("Plan umbenennen", isPresented: $renames) {
            TextField("Name", text: $name)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") {
                guard var copy = plan, !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                copy.name = name.trimmingCharacters(in: .whitespaces)
                app.save(copy)
            }
        }
        .alert("Plan löschen?", isPresented: $confirmsDelete) {
            Button("Löschen", role: .destructive) {
                if let plan { app.delete(plan) }
                dismiss()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { Text(unhyphenated: "Deine protokollierten Trainings bleiben erhalten.") }
        .sheet(isPresented: $showsBuilder) { PlanBuilderView(muscles: Set(plan?.split == .custom ? plan?.focus ?? [] : [])) }
    }

    private func sessions(_ plan: TrainingPlan) -> some View {
        let next = plan.isActive ? plan.nextSession(after: app.workouts)?.id : nil
        return Block("Einheiten") {
            VStack(spacing: 0) {
                ForEach(plan.sessions) { session in
                    NavigationLink(value: Route.session(plan: plan.id, session: session.id)) { SessionRow(session: session, isNext: session.id == next) }
                        .buttonStyle(.row)
                    if session.id != plan.sessions.last?.id { Hairline() }
                }
            }
        }
    }
}

struct SessionRow: View {
    @Environment(AppModel.self) private var app
    let session: PlannedSession
    var isNext = false

    var body: some View {
        HStack(spacing: 14) {
            BodyMapThumbnail(muscles: Set(session.focus)).frame(width: 84, height: 88)
            VStack(alignment: .leading, spacing: 3) {
                if isNext { Text("Als Nächstes").font(.system(.footnote, weight: .semibold)).foregroundStyle(Palette.red) }
                Text(session.name).font(.system(.body, weight: .semibold)).foregroundStyle(Palette.ink)
                Text(session.exercises.compactMap { app.library[$0.exerciseID]?.shortName }.joined(separator: ", ")).font(.footnote).foregroundStyle(Palette.inkSecondary).lineLimit(2).multilineTextAlignment(.leading)
                Text(Fmt.minutes(session.minutes) + ", " + Count.exercises(session.exercises.count)).font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(.footnote, weight: .semibold)).foregroundStyle(Palette.inkTertiary)
        }
        .padding(.vertical, 8)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Einheit aus dem Plan ansehen und starten.
struct SessionView: View {
    @Environment(AppModel.self) private var app
    let planID: UUID
    let sessionID: UUID
    @State private var showsReadiness = false
    @State private var showsEditor = false

    private var plan: TrainingPlan? { app.plans.first { $0.id == planID } }
    private var session: PlannedSession? { plan?.sessions.first { $0.id == sessionID } }

    var body: some View {
        ScrollView {
            if let session {
                VStack(alignment: .leading, spacing: Space.block) {
                    SessionHeader(session: session)
                    if !session.warmup.isEmpty {
                        Block("Aufwärmen") {
                            VStack(spacing: 0) {
                                ForEach(session.warmup) { planned in
                                    if let exercise = app.library[planned.exerciseID] {
                                        NavigationLink(value: Route.exercise(exercise.id)) { LinkRow(title: exercise.name, value: SetText.plan(planned, exercise: exercise)) }.buttonStyle(.row)
                                    }
                                }
                            }
                        }
                    }
                    Block("Übungen") { SessionExerciseList(session: session) }
                }
                .padding(Space.page)
            } else {
                EmptyHint(title: "Einheit nicht gefunden", text: "Der Plan wurde inzwischen geändert.").padding(Space.page)
            }
        }
        .page()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Bearbeiten") { showsEditor = true }.disabled(session == nil) } }
        .bottomBar { Button("Training starten", action: start).buttonStyle(.primary).disabled(session == nil).accessibilityIdentifier("session.start") }
        .sheet(isPresented: $showsReadiness) { if let session { ReadinessSheet(session: session, planID: planID) } }
        .sheet(isPresented: $showsEditor) { if let plan, let session { SessionEditor(plan: plan, session: session) } }
    }

    private func start() {
        guard let session else { return }
        if app.active != nil { app.showsWorkout = true } else if app.settings.asksReadiness { showsReadiness = true } else { app.start(session, planID: planID) }
    }
}
