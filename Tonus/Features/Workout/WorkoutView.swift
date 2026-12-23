import SwiftUI
import TonusCore

/// Vollbild während des Trainings: eine Übung nach der anderen, die Eingabe immer am Daumen.
struct WorkoutView: View {
    @Environment(AppModel.self) private var app
    let workout: ActiveWorkout

    @State private var showsList = false
    @State private var showsSummary = false
    @State private var confirmsFinish = false
    @State private var asksNotifications = false
    /// „Training beenden“ in der Liste: Der Dialog kann erst erscheinen, wenn das Blatt ganz geschlossen ist.
    @State private var finishesAfterList = false

    var body: some View {
        NavigationStack {
            Group {
                if workout.isWarmup {
                    WarmupPage(workout: workout)
                } else if let logged = workout.current, let exercise = workout.currentExercise {
                    ExercisePage(workout: workout, logged: logged, exercise: exercise, finish: requestFinish)
                        .id(logged.id)
                        .transition(.opacity)
                } else {
                    EmptyHint(title: "Noch keine Übung", text: "Füge über die Liste oben rechts eine Übung hinzu.")
                        .padding(Space.page)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .page()
            .animation(.snappy(duration: 0.25), value: workout.index)
            .safeAreaInset(edge: .top, spacing: 0) { WorkoutSegments(workout: workout).padding(.horizontal, Space.page).padding(.vertical, 8).background(Palette.background) }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarItems }
            .toolbarBackground(Palette.background, for: .navigationBar)
            .navigationDestination(isPresented: $showsSummary) { WorkoutSummaryView(workout: workout) }
        }
        .sheet(isPresented: $showsList, onDismiss: {
            guard finishesAfterList else { return }
            finishesAfterList = false
            requestFinish()
        }) {
            WorkoutListSheet(workout: workout) { finishesAfterList = true; showsList = false }
        }
        .confirmationDialog("Training beenden?", isPresented: $confirmsFinish, titleVisibility: .visible) {
            if workout.doneSets > 0 { Button("Beenden und auswerten") { showsSummary = true } }
            Button("Training verwerfen", role: .destructive) { discard() }
            Button("Weiter trainieren", role: .cancel) {}
        } message: {
            Text(workout.doneSets > 0 ? "Noch offen: \(Count.sets(workout.totalSets - workout.doneSets)). Erledigte Sätze zählen, offene nicht." : "Du hast noch keinen Satz abgeschlossen.")
        }
        .alert("Ende der Pause melden?", isPresented: $asksNotifications) {
            Button("Ja") { Task { _ = await NotificationService.requestPermission() } }
            Button("Nein", role: .cancel) { app.updateSettings { $0.restSound = false } }
        } message: {
            Text("Dann meldet sich Tonus auch bei gesperrtem iPhone, wenn es weitergeht. iOS fragt dich danach nach der Erlaubnis für Mitteilungen.")
        }
        .task { await offerRestNotification() }
        .onAppear { updateIdleTimer(true) }
        .onDisappear { updateIdleTimer(false) }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { app.showsWorkout = false } label: { Image(systemName: "chevron.down").fontWeight(.semibold) }
                .accessibilityLabel("Training minimieren")
        }
        ToolbarItem(placement: .principal) {
            Text(workout.log.startedAt, style: .timer)
                .font(.figureSmall.monospacedDigit())
                .frame(minWidth: 90)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Trainingsdauer")
                .accessibilityValue(Text(workout.log.startedAt, style: .timer))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { showsList = true } label: { Image(systemName: "list.bullet") }
                .accessibilityLabel("Alle Übungen")
                .accessibilityIdentifier("workout.list")
        }
    }

    private func offerRestNotification() async {
        #if DEBUG
        if DebugSeed.isUITest { return }
        #endif
        guard app.settings.autoRest, app.settings.restSound, await NotificationService.wasNeverAsked() else { return }
        asksNotifications = true
    }

    private func requestFinish() {
        if workout.isComplete { showsSummary = true } else { confirmsFinish = true }
    }

    private func discard() {
        workout.stopTimers()
        app.discard(workout.log)
        app.showsWorkout = false
    }

    private func updateIdleTimer(_ training: Bool) {
        UIApplication.shared.isIdleTimerDisabled = training && app.settings.keepAwake
    }
}

/// Fortschritt über alle Übungen: grün erledigt, rot in Arbeit.
private struct WorkoutSegments: View {
    let workout: ActiveWorkout

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(workout.log.exercises.enumerated()), id: \.element.id) { i, exercise in
                let done = exercise.sets.filter(\.isDone).count
                let share = exercise.sets.isEmpty ? 0 : Double(done) / Double(exercise.sets.count)
                Meter(share: share, tint: share >= 1 ? Palette.green : Palette.red, height: i == workout.index ? 7 : 4)
                    .contentShape(.rect.inset(by: -8))
                    .onTapGesture { workout.go(to: i) }
            }
        }
        .frame(height: 8)
        .animation(.snappy, value: workout.doneSets)
        .accessibilityElement()
        .accessibilityLabel("Fortschritt")
        .accessibilityValue(Count.setsDone(workout.doneSets, of: workout.totalSets))
    }
}

// MARK: Aufwärmen

private struct WarmupPage: View {
    @Environment(AppModel.self) private var app
    let workout: ActiveWorkout
    @State private var detail: Exercise?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Aufwärmen").font(.screenTitle)
                    Text("Bereitet Gelenke und Muskeln auf die heutigen Übungen vor.").foregroundStyle(Palette.inkSecondary)
                }
                VStack(spacing: 0) {
                    ForEach(workout.warmup) { planned in
                        if let exercise = app.library[planned.exerciseID] {
                            row(planned, exercise)
                            if planned.id != workout.warmup.last?.id { Hairline() }
                        }
                    }
                }
            }
            .padding(Space.page)
        }
        .bottomBar {
            Button(workout.warmupDone.count == workout.warmup.count ? "Zum Training" : "Aufwärmen beenden") { workout.goToNext() }
                .buttonStyle(.primary)
                .accessibilityIdentifier("workout.start")
        }
        .sheet(item: $detail) { ExerciseDetailSheet(exercise: $0) }
    }

    private func row(_ planned: PlannedExercise, _ exercise: Exercise) -> some View {
        let isDone = workout.warmupDone.contains(planned.id)
        return HStack(spacing: 14) {
            Button { detail = exercise } label: {
                ExerciseThumbnail(exercise: exercise).frame(width: 76, height: 68)
            }
            .buttonStyle(.row)
            .accessibilityLabel("Anleitung zu \(exercise.name)")
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name).font(.system(.body, weight: .medium)).strikethrough(isDone, color: Palette.inkTertiary)
                Text(SetText.plan(planned, exercise: exercise)).font(.subheadline).foregroundStyle(Palette.inkSecondary)
            }
            Spacer()
            CheckMark(isOn: isDone)
        }
        .padding(.vertical, 8)
        .contentShape(.rect)
        .onTapGesture {
            Haptics.tap()
            if isDone { workout.warmupDone.remove(planned.id) } else { workout.warmupDone.insert(planned.id) }
        }
        .accessibilityAddTraits(isDone ? [.isButton, .isSelected] : .isButton)
    }
}

struct CheckMark: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(Palette.line, lineWidth: 1.5).opacity(isOn ? 0 : 1)
            Circle().fill(Palette.green).scaleEffect(isOn ? 1 : 0.4).opacity(isOn ? 1 : 0)
            Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white).opacity(isOn ? 1 : 0)
        }
        .frame(width: 28, height: 28)
        .animation(.snappy(duration: 0.2), value: isOn)
        .accessibilityHidden(true)
    }
}

// MARK: Übung

private struct ExercisePage: View {
    @Environment(AppModel.self) private var app
    let workout: ActiveWorkout
    let logged: LoggedExercise
    let exercise: Exercise
    let finish: () -> Void

    /// Bereits erledigter Satz, der gerade korrigiert wird.
    @State private var editing: UUID?
    @State private var showsDetail = false
    @State private var showsSwap = false
    @State private var showsNote = false

    private var state: ExerciseState? { app.coach.exercises[exercise.id] }

    var body: some View {
        ScrollViewReader { proxy in
            page.onChange(of: workout.openSet?.id) { _, id in reveal(id, proxy) }
        }
        .bottomBar { panel }
        .sheet(isPresented: $showsDetail) { ExerciseDetailSheet(exercise: exercise) }
        .sheet(isPresented: $showsSwap) {
            ExercisePicker(title: "Übung tauschen", alternativesFor: exercise) { workout.swap(to: $0) }
        }
        .sheet(isPresented: $showsNote) { NoteSheet(text: logged.note ?? "") { workout.setNote($0) } }
    }

    /// Hält den nächsten Satz über der Eingabeleiste sichtbar, sobald sie ihre neue Höhe hat.
    private func reveal(_ id: UUID?, _ proxy: ScrollViewProxy) {
        guard let id else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            withAnimation(.snappy) { proxy.scrollTo(SetMarker(id: id)) }
        }
    }

    private struct SetMarker: Hashable { let id: UUID }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ExerciseFigureView(exercise: exercise, isPlaying: editing == nil)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .topTrailing) {
                        Button { showsDetail = true } label: {
                            Image(systemName: "info").font(.system(.subheadline, weight: .bold)).frame(width: 40, height: 40).background(Palette.control, in: .circle)
                        }
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel("Anleitung anzeigen")
                    }
                header
                sets
                if logged.sets.allSatisfy(\.isDone), !logged.sets.isEmpty { FeedbackView(workout: workout, logged: logged, exercise: exercise) }
                actions
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            FittingTitle(exercise.name, size: 28)
                .accessibilityAddTraits(.isHeader)
            if let target = logged.target {
                Text(targetText(target)).font(.body).foregroundStyle(Palette.inkSecondary)
            }
            if let partner = workout.partnerIndex.flatMap({ workout.exercise(at: $0) }) {
                Label("Im Wechsel mit \(partner.name)", systemImage: "arrow.left.arrow.right").font(.subheadline).foregroundStyle(Palette.inkSecondary)
            }
            if let last = state?.lastSets, !last.isEmpty, let day = state?.lastDay {
                Text("Zuletzt am \(DateText.short(day)): \(SetText.list(last, exercise: exercise))")
                    .font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            if let reason { AdviceLine(change: reason.change, text: reason.reason).padding(.top, 2) }
        }
    }

    private var reason: LoadAdvice? {
        guard let target = logged.target, logged.workSets.isEmpty else { return nil }
        return app.advisor.advice(for: exercise, target: target, state: state)
    }

    private func targetText(_ target: PlannedExercise) -> String {
        let plan = SetText.plan(target, exercise: exercise)
        guard exercise.tracking.usesReps else { return plan }
        return String(localized: "\(plan), am Ende noch \(target.reserve) sauber möglich")
    }

    private var sets: some View {
        VStack(spacing: 0) {
            ForEach(Array(logged.sets.enumerated()), id: \.element.id) { i, set in
                SetRow(number: number(of: i), set: set, exercise: exercise, isCurrent: set.id == (editing ?? workout.openSet?.id))
                    // Etwas höher als die Zeile, damit sie nicht im weichen Rand der Leiste landet.
                    .background(alignment: .top) { Color.clear.frame(height: 82).id(SetMarker(id: set.id)) }
                    .contentShape(.rect)
                    .onTapGesture { if set.isDone { editing = editing == set.id ? nil : set.id } }
                    .contextMenu {
                        if set.isDone { Button("Wieder öffnen", systemImage: "arrow.uturn.backward") { workout.reopen(set.id) } }
                        Button("Satz löschen", systemImage: "trash", role: .destructive) { workout.removeSet(set.id) }
                    }
                    .accessibilityHint(set.isDone ? "Doppeltippen zum Korrigieren" : "")
                if i < logged.sets.count - 1 { Hairline() }
            }
        }
    }

    private func number(of index: Int) -> Int? {
        logged.sets[index].kind == .warmup ? nil : logged.sets[...index].filter { $0.kind == .work }.count
    }

    private var actions: some View {
        FlowLayout(spacing: 8) {
            Button("Satz hinzufügen", systemImage: "plus") { workout.addSet() }
            Button("Tauschen", systemImage: "arrow.triangle.2.circlepath") { showsSwap = true }
            Button(logged.note == nil ? "Notiz" : "Notiz ändern", systemImage: "square.and.pencil") { showsNote = true }
        }
        .buttonStyle(.secondaryCompact)
        .font(.subheadline)
    }

    @ViewBuilder
    private var panel: some View {
        if let id = editing, let set = workout.logged(id) {
            SetPanel(workout: workout, set: set, exercise: exercise, isCorrection: true) { editing = nil }
        } else if workout.rest != nil {
            RestPanel(workout: workout)
        } else if let set = workout.openSet {
            SetPanel(workout: workout, set: set, exercise: exercise, isCorrection: false) { workout.complete(set.id); Haptics.plate() }
        } else if workout.isComplete {
            Button("Training abschließen", action: finish).buttonStyle(.primary).accessibilityIdentifier("workout.finish")
        } else {
            Button("Nächste Übung") { workout.goToNext() }.buttonStyle(.primary).accessibilityIdentifier("workout.next")
        }
    }
}

/// Vorschlag des Coaches mit Begründung.
struct AdviceLine: View {
    let change: LoadAdvice.Change
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(.system(.footnote, weight: .bold)).foregroundStyle(tint).accessibilityHidden(true)
            Text(text).font(.subheadline).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var symbol: String {
        switch change {
        case .first: "hand.raised"
        case .up: "arrow.up"
        case .same: "equal"
        case .down: "arrow.down"
        }
    }

    private var tint: Color {
        switch change {
        case .up: Palette.red
        case .down: Palette.blue
        case .first, .same: Palette.inkSecondary
        }
    }
}

private struct SetRow: View {
    /// nil = Aufwärmsatz.
    let number: Int?
    let set: LoggedSet
    let exercise: Exercise
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 14) {
            Text(number.map(String.init) ?? "A")
                .font(.figureSmall)
                .foregroundStyle(isCurrent ? Palette.onInk : Palette.inkSecondary)
                .frame(width: 32, height: 32)
                .background(isCurrent ? Palette.ink : Color.clear, in: .circle)
                .accessibilityLabel(number.map { "Satz \($0)" } ?? "Aufwärmsatz")
            VStack(alignment: .leading, spacing: 1) {
                Text(SetText.target(set, exercise: exercise)).font(.system(.body, weight: isCurrent || set.isDone ? .semibold : .regular)).monospacedDigit()
                    .foregroundStyle(set.isDone || isCurrent ? Palette.ink : Palette.inkSecondary)
                if let reserve = set.reserve, set.isDone { Text(reserve >= 4 ? "4 oder mehr in Reserve" : "\(reserve) in Reserve").font(.footnote).foregroundStyle(Palette.inkSecondary) }
            }
            Spacer()
            CheckMark(isOn: set.isDone)
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
        .accessibilityValue(set.isDone ? "erledigt" : "offen")
    }
}

/// Rückmeldung nach dem letzten Satz. Daraus lernt der Coach.
private struct FeedbackView: View {
    let workout: ActiveWorkout
    let logged: LoggedExercise
    let exercise: Exercise

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Wie war’s?").font(.blockTitle)
            FlowLayout(spacing: 8) {
                ForEach(EffortFeedback.allCases) { value in
                    Chip(title: value.title, isOn: logged.effort == value) { workout.setFeedback(effort: value) }
                }
            }
            FlowLayout(spacing: 8) {
                ForEach(TechniqueFeedback.allCases) { value in
                    Chip(title: value.title, isOn: logged.technique == value) { workout.setFeedback(technique: value) }
                }
                Chip(title: String(localized: "Unangenehm im Gelenk"), isOn: logged.discomfort) { workout.toggleDiscomfort() }
            }
            if logged.discomfort {
                Text("Der Coach schlägt dir eine angenehmere Alternative vor. Bei anhaltenden Schmerzen bitte ärztlich abklären lassen.")
                    .font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct NoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var text: String
    let save: (String) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .focused($focused)
                .scrollContentBackground(.hidden)
                .padding(Space.page)
                .page()
                .navigationTitle("Notiz")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Sichern") { save(text.trimmingCharacters(in: .whitespacesAndNewlines)); dismiss() } }
                }
                .onAppear { focused = true }
        }
        .presentationDetents([.medium])
    }
}
