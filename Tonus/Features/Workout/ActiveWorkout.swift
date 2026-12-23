import Foundation
import Observation
import TonusCore

/// Laufendes Training: aktuelle Übung, Sätze, Pausen und Live-Aktivität.
/// Jede Änderung wird sofort gespeichert und übersteht so auch einen Neustart der App.
@MainActor
@Observable
final class ActiveWorkout {
    struct Rest: Equatable {
        var start: Date
        var end: Date
    }

    private(set) var log: WorkoutLog
    /// Bewegungen zum Aufwärmen, nur zum Abhaken.
    private(set) var warmup: [PlannedExercise]
    var warmupDone: Set<UUID> = []
    /// Angezeigte Übung. -1 steht für das Aufwärmen.
    var index: Int
    private(set) var rest: Rest?
    /// Startzeit einer laufenden Halteübung.
    private(set) var holdStart: Date?
    /// Zuletzt abgeschlossener Satz, um in der Pause die Reserve anzugeben.
    private(set) var justDone: UUID?

    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private let activity = WorkoutActivityController()
    @ObservationIgnored private var restTask: Task<Void, Never>?

    /// `adaptsLoad` ist aus, wenn trotz schwacher Tagesform wie geplant trainiert werden soll.
    init(session: PlannedSession, planID: UUID?, readiness: ReadinessCheck?, adaptsLoad: Bool = true, app: AppModel) {
        self.app = app
        warmup = session.warmup
        index = session.warmup.isEmpty ? 0 : -1
        log = WorkoutLog(title: session.name, planID: planID, plannedSessionID: planID == nil ? nil : session.id, readiness: readiness)
        let level = adaptsLoad ? readiness.map { app.readiness($0, focus: session.focus).level } ?? .normal : .normal
        // Inzwischen gelöschte eigene Übungen fallen weg.
        log.exercises = session.exercises.filter { app.library[$0.exerciseID] != nil }.map { prepare($0, readiness: level) }
        activity.start(title: log.title, startedAt: log.startedAt, state: activityState)
    }

    init(resuming log: WorkoutLog, app: AppModel) {
        self.app = app
        self.log = log
        warmup = []
        index = log.exercises.firstIndex { $0.sets.contains { !$0.isDone } } ?? max(0, log.exercises.count - 1)
    }

    // MARK: Aufbau

    private func prepare(_ planned: PlannedExercise, readiness: ReadinessLevel = .normal, swappedFrom: String? = nil) -> LoggedExercise {
        guard let exercise = app.library[planned.exerciseID] else { return LoggedExercise(exerciseID: planned.exerciseID, target: planned) }
        let planned = TrainingRules(app.profile).limited(planned, for: exercise)
        let advice = app.advisor.advice(for: exercise, target: planned, state: app.coach.exercises[exercise.id], readiness: readiness)
        var target = planned
        target.low = advice.low
        target.high = max(advice.low, advice.high)
        let goal = advice.change == .first ? planned.low : max(advice.low, min(advice.high, (lastBest(exercise) ?? advice.low)))
        let set = LoggedSet(weight: advice.weight, reps: exercise.tracking.usesReps ? goal : nil, seconds: exercise.tracking.usesTime ? (exercise.tracking == .minutes ? goal * 60 : goal) : nil, reserve: nil)
        var sets = app.advisor.warmupSets(for: exercise, workWeight: advice.weight)
        for _ in 0 ..< max(1, planned.sets) {
            var copy = set
            copy.id = UUID()
            sets.append(copy)
        }
        return LoggedExercise(exerciseID: exercise.id, target: target, sets: sets, swappedFrom: swappedFrom)
    }

    private func lastBest(_ exercise: Exercise) -> Int? {
        let sets = app.coach.exercises[exercise.id]?.lastSets ?? []
        return exercise.tracking.usesReps ? sets.compactMap(\.reps).max() : sets.compactMap(\.seconds).max().map { exercise.tracking == .minutes ? $0 / 60 : $0 }
    }

    // MARK: Abfragen

    var isWarmup: Bool { index < 0 }
    var current: LoggedExercise? { log.exercises.indices.contains(index) ? log.exercises[index] : nil }
    var currentExercise: Exercise? { current.flatMap { app.library[$0.exerciseID] } }
    /// Nächster offener Satz der angezeigten Übung.
    var openSet: LoggedSet? { current?.sets.first { !$0.isDone } }
    var totalSets: Int { log.exercises.reduce(0) { $0 + $1.sets.count } }
    var doneSets: Int { log.exercises.reduce(0) { $0 + $1.sets.filter(\.isDone).count } }
    var isComplete: Bool { !log.exercises.isEmpty && log.exercises.allSatisfy { $0.sets.allSatisfy(\.isDone) } }

    func exercise(at index: Int) -> Exercise? { log.exercises.indices.contains(index) ? app.library[log.exercises[index].exerciseID] : nil }

    /// Übung, mit der die aktuelle im Wechsel ausgeführt wird.
    var partnerIndex: Int? {
        guard let group = current?.target?.superset else { return nil }
        return log.exercises.indices.first { $0 != index && log.exercises[$0].target?.superset == group }
    }

    /// Nächste Übung mit offenen Sätzen, zuerst hinter der aktuellen.
    private var nextOpenIndex: Int? {
        let open = log.exercises.indices.filter { i in log.exercises[i].sets.contains { !$0.isDone } }
        return open.first { $0 > index } ?? open.first
    }

    // MARK: Sätze

    /// Arbeitet auf einer Kopie, damit `work` dabei andere Werte dieses Objekts lesen darf.
    private func change(_ work: (inout WorkoutLog) -> Void) {
        var copy = log
        work(&copy)
        log = copy
        app.saveProgress(copy)
    }

    /// Ändert einen Satz. Ein neues Gewicht gilt auch für die folgenden, noch offenen Sätze.
    func edit(_ setID: UUID, _ work: (inout LoggedSet) -> Void) {
        guard let e = log.exercises.firstIndex(where: { $0.sets.contains { $0.id == setID } }), let s = log.exercises[e].sets.firstIndex(where: { $0.id == setID }) else { return }
        change { log in
            let old = log.exercises[e].sets[s]
            work(&log.exercises[e].sets[s])
            let new = log.exercises[e].sets[s]
            guard new.weight != old.weight, new.kind == .work else { return }
            for i in log.exercises[e].sets.indices where i > s && !log.exercises[e].sets[i].isDone && log.exercises[e].sets[i].weight == old.weight { log.exercises[e].sets[i].weight = new.weight }
        }
    }

    func complete(_ setID: UUID) {
        let done = Date()
        edit(setID) { $0.completedAt = done }
        holdStart = nil
        guard let current, let exercise = currentExercise else { return }
        let set = current.sets.first { $0.id == setID }
        justDone = set?.kind == .work && exercise.tracking != .minutes ? setID : nil
        let isLast = isComplete
        // Im Wechsel: direkt zur Partnerübung, die Pause folgt nach beiden.
        if set?.kind == .work, let partner = partnerIndex, log.exercises[partner].workSets.count < current.workSets.count, log.exercises[partner].sets.contains(where: { !$0.isDone }) {
            index = partner
            updateActivity()
            return
        }
        // Nach der zweiten Übung des Paars geht es bei der ersten weiter. Erst wechseln, dann pausieren,
        // damit die Mitteilung den richtigen Satz nennt. Aufwärmsätze lösen keinen Wechsel aus.
        if set?.kind == .work, let partner = partnerIndex, log.exercises[partner].sets.contains(where: { !$0.isDone }), log.exercises[partner].workSets.count <= current.workSets.count { index = partner }
        if app.settings.autoRest, !isLast {
            let seconds = set?.kind == .warmup ? 45 : (current.target?.rest ?? exercise.rest)
            if seconds > 0 { startRest(seconds: seconds) }
        }
        updateActivity()
    }

    func reopen(_ setID: UUID) {
        edit(setID) { $0.completedAt = nil }
        updateActivity()
    }

    func addSet() {
        guard log.exercises.indices.contains(index) else { return }
        change { log in
            var set = log.exercises[index].sets.last ?? LoggedSet()
            set.id = UUID()
            set.kind = .work
            set.completedAt = nil
            log.exercises[index].sets.append(set)
        }
        updateActivity()
    }

    func removeSet(_ setID: UUID) {
        change { log in for e in log.exercises.indices { log.exercises[e].sets.removeAll { $0.id == setID } } }
        updateActivity()
    }

    // MARK: Übungen

    func setFeedback(effort: EffortFeedback? = nil, technique: TechniqueFeedback? = nil) {
        guard log.exercises.indices.contains(index) else { return }
        change { log in
            if let effort { log.exercises[index].effort = log.exercises[index].effort == effort ? nil : effort }
            if let technique { log.exercises[index].technique = log.exercises[index].technique == technique ? nil : technique }
        }
    }

    func toggleDiscomfort() {
        guard log.exercises.indices.contains(index) else { return }
        change { $0.exercises[index].discomfort.toggle() }
    }

    func setNote(_ text: String) {
        guard log.exercises.indices.contains(index) else { return }
        change { $0.exercises[index].note = text.isEmpty ? nil : text }
    }

    /// Tauscht die aktuelle Übung aus. Erledigte Sätze der alten Übung bleiben erhalten.
    func swap(to exercise: Exercise) {
        guard let old = current else { return }
        let base = old.target ?? app.generator.plannedExercise(exercise, profile: app.profile)
        var planned = app.generator.replace(base, with: exercise, profile: app.profile)
        let done = old.sets.filter(\.isDone)
        planned.sets = max(1, planned.sets - done.filter { $0.kind == .work }.count)
        let replacement = prepare(planned, swappedFrom: old.swappedFrom ?? old.exerciseID)
        change { log in
            if done.isEmpty {
                log.exercises[index] = replacement
            } else {
                log.exercises[index].sets = done
                // Das Paar läuft mit der neuen Übung weiter.
                log.exercises[index].target?.superset = nil
                log.exercises.insert(replacement, at: index + 1)
            }
        }
        if !done.isEmpty { index += 1 }
        updateActivity()
    }

    func add(_ exercise: Exercise) {
        let new = prepare(app.generator.plannedExercise(exercise, profile: app.profile))
        change { $0.exercises.append(new) }
        updateActivity()
    }

    func removeExercise(at position: Int) {
        guard log.exercises.indices.contains(position) else { return }
        change { $0.exercises.remove(at: position) }
        guard !isWarmup else { return }
        index = min(max(0, position < index ? index - 1 : index), max(0, log.exercises.count - 1))
        updateActivity()
    }

    func move(from source: IndexSet, to destination: Int) {
        let id = current?.id
        change { $0.exercises.move(fromOffsets: source, toOffset: destination) }
        if let id, let position = log.exercises.firstIndex(where: { $0.id == id }) { index = position }
    }

    func go(to position: Int) {
        holdStart = nil
        index = position
        updateActivity()
    }

    func goToNext() {
        if isWarmup { go(to: 0) } else if let next = nextOpenIndex { go(to: next) }
    }

    // MARK: Zeit

    func startRest(seconds: Int) {
        let now = Date()
        rest = Rest(start: now, end: now.addingTimeInterval(Double(seconds)))
        scheduleRest()
    }

    func extendRest(by seconds: Int) {
        guard var current = rest else { return }
        current.end = current.end.addingTimeInterval(Double(seconds))
        if current.end <= Date() { endRest() } else { rest = current; scheduleRest() }
    }

    func endRest() {
        restTask?.cancel()
        rest = nil
        NotificationService.cancelRest()
        updateActivity()
    }

    private func scheduleRest() {
        guard let rest else { return }
        NotificationService.scheduleRest(end: rest.end, next: nextText, sound: app.settings.restSound)
        updateActivity()
        restTask?.cancel()
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, rest.end.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self else { return }
            self.rest = nil
            Haptics.success()
            self.updateActivity()
        }
    }

    /// Nach Rückkehr in die App: abgelaufene Pausen schließen und die Live-Aktivität wieder aufnehmen.
    func becameActive() {
        if let rest, rest.end <= Date() {
            restTask?.cancel()
            self.rest = nil
        }
        if activity.isRunning { updateActivity() } else { activity.start(title: log.title, startedAt: log.startedAt, state: activityState) }
    }

    /// Sinnvolles Ende: Wer das Training vergessen hat zu beenden, bekommt keine stundenlange Dauer.
    var suggestedEnd: Date {
        let last = log.exercises.flatMap(\.sets).compactMap(\.completedAt).max() ?? log.startedAt
        return Date().timeIntervalSince(last) > 1800 ? last.addingTimeInterval(60) : Date()
    }

    /// Nimmt eine gestoppte Zeit in den offenen Satz auf.
    func logged(_ setID: UUID) -> LoggedSet? { log.exercises.lazy.flatMap(\.sets).first { $0.id == setID } }

    func startHold() { holdStart = Date() }

    func stopHold() -> Int? {
        guard let start = holdStart else { return nil }
        holdStart = nil
        return max(1, Int(Date().timeIntervalSince(start).rounded()))
    }

    func stopTimers() {
        restTask?.cancel()
        rest = nil
        holdStart = nil
        NotificationService.cancelRest()
        activity.end()
    }

    // MARK: Abschluss

    /// Fertiges Protokoll ohne offene Sätze.
    func finished(effort: Int?, note: String?, end: Date) -> WorkoutLog {
        var result = log
        result.exercises = log.exercises.compactMap { exercise in
            var exercise = exercise
            exercise.sets.removeAll { !$0.isDone }
            return exercise.sets.isEmpty ? nil : exercise
        }
        result.endedAt = end
        result.perceivedEffort = effort
        result.note = note?.isEmpty == false ? note : nil
        return result
    }

    // MARK: Live-Aktivität

    private var nextText: String {
        guard let exercise = currentExercise else { return log.title }
        guard let set = openSet else { return nextOpenIndex.flatMap { self.exercise(at: $0) }.map { String(localized: "Als Nächstes: \($0.name)") } ?? log.title }
        return "\(exercise.name): \(SetText.target(set, exercise: exercise))"
    }

    private var activityState: WorkoutActivityAttributes.ContentState {
        let name = isWarmup ? String(localized: "Aufwärmen") : (currentExercise?.name ?? log.title)
        let detail = isWarmup ? "" : openSet.flatMap { set in currentExercise.map { SetText.target(set, exercise: $0) } } ?? String(localized: "Alle Sätze erledigt")
        return .init(exercise: name, detail: detail, doneSets: doneSets, totalSets: totalSets, restStart: rest?.start, restEnd: rest?.end)
    }

    private func updateActivity() { activity.update(activityState) }
}

/// Einheitliche Schreibweise für Sätze.
enum SetText {
    /// „62,5 kg × 8“, „12 Wdh.“, „45 s“
    static func target(_ set: LoggedSet, exercise: Exercise) -> String { text(weight: set.weight, reps: set.reps, seconds: set.seconds, exercise: exercise) }

    static func text(weight: Double?, reps: Int?, seconds: Int?, exercise: Exercise) -> String {
        var parts: [String] = []
        let load = weight.flatMap { $0 > 0 ? $0 : nil }
        switch exercise.tracking {
        case .weightReps:
            if let load { return Fmt.kg(load) + " × \(reps ?? 0)" }
            return String(localized: "\(reps ?? 0) Wdh.")
        case .bodyweightReps:
            parts.append(String(localized: "\(reps ?? 0) Wdh."))
            if let load { parts.append("+ " + Fmt.kg(load)) }
        case .assistedReps:
            parts.append(String(localized: "\(reps ?? 0) Wdh."))
            if let load { parts.append(String(localized: "mit \(Fmt.kg(load)) Hilfe")) }
        case .duration, .weightDuration:
            parts.append(Fmt.seconds(seconds ?? 0))
            if let load { parts.append(String(localized: "mit \(Fmt.kg(load))")) }
        case .minutes: parts.append(Fmt.minutes(max(1, (seconds ?? 0) / 60)))
        }
        return parts.joined(separator: " ")
    }

    /// Mehrere Sätze kurz gefasst: „60 kg × 10, 10, 8; 55 kg × 12“, „12, 10 Wdh.“
    static func list(_ sets: [LoggedSet], exercise: Exercise) -> String {
        guard exercise.tracking.usesReps else { return sets.map { target($0, exercise: exercise) }.joined(separator: ", ") }
        var groups: [(load: Double?, reps: [Int])] = []
        for set in sets {
            let load = set.weight.flatMap { $0 > 0 ? $0 : nil }
            if let last = groups.indices.last, groups[last].load == load { groups[last].reps.append(set.reps ?? 0) } else { groups.append((load, [set.reps ?? 0])) }
        }
        return groups.map { group in
            let reps = group.reps.map(String.init).joined(separator: ", ")
            guard let load = group.load else { return String(localized: "\(reps) Wdh.") }
            return switch exercise.tracking {
            case .weightReps: Fmt.kg(load) + " × " + reps
            case .assistedReps: String(localized: "\(reps) Wdh. mit \(Fmt.kg(load)) Hilfe")
            default: String(localized: "\(reps) Wdh. + \(Fmt.kg(load))")
            }
        }.joined(separator: "; ")
    }

    /// Ziel einer geplanten Übung: „3 × 8–10“, „3 × 30–45 s“, „20 Min.“
    static func plan(_ planned: PlannedExercise, exercise: Exercise?) -> String {
        guard let exercise else { return "\(planned.sets) × \(planned.targetText)" }
        switch exercise.tracking {
        case .weightReps, .bodyweightReps, .assistedReps: return "\(planned.sets) × \(planned.targetText)" + (exercise.unilateral ? " " + String(localized: "pro Seite") : "")
        case .duration, .weightDuration: return "\(planned.sets) × \(planned.targetText) s" + (exercise.unilateral ? " " + String(localized: "pro Seite") : "")
        case .minutes: return "\(planned.targetText) Min."
        }
    }
}
