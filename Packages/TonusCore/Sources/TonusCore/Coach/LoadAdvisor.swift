import Foundation

public struct LoadAdvice: Equatable, Sendable {
    public enum Change: Sendable { case first, up, same, down }

    /// Vorschlag in kg; nil, wenn kein seriöser Vorschlag möglich ist oder ohne Gewicht trainiert wird.
    public let weight: Double?
    public let low: Int
    public let high: Int
    public let change: Change
    public let reason: String
}

/// Schlägt Gewicht und Wiederholungen für die nächste Einheit vor (doppelte Progression):
/// erst mehr Wiederholungen im Zielbereich, dann mehr Gewicht.
public struct LoadAdvisor: Sendable {
    let rules: TrainingRules
    let settings: AppSettings
    /// Nötig, um die nächste Stufe einer Körpergewichtsübung beim Namen zu nennen.
    let library: ExerciseLibrary?

    public init(profile: UserProfile, settings: AppSettings, library: ExerciseLibrary? = nil) {
        rules = TrainingRules(profile)
        self.settings = settings
        self.library = library
    }

    /// Kleinster Gewichtsschritt der Übung.
    public func step(for exercise: Exercise) -> Double {
        let gear = exercise.allEquipment
        if gear.contains(.barbell) || gear.contains(.ezBar) { return settings.barbellStep }
        if gear.contains(.dumbbell) || gear.contains(.kettlebell) { return settings.dumbbellStep }
        return settings.machineStep
    }

    public func advice(for exercise: Exercise, target: PlannedExercise, state: ExerciseState?, readiness: ReadinessLevel = .normal, on day: DayKey = .today()) -> LoadAdvice {
        func result(_ weight: Double?, _ change: LoadAdvice.Change, _ reason: String, low: Int? = nil, high: Int? = nil) -> LoadAdvice {
            LoadAdvice(weight: weight, low: low ?? target.low, high: high ?? target.high, change: change, reason: reason)
        }
        guard let state, state.sessions > 0 else {
            return result(nil, .first, exercise.isLoaded
                ? L("Erstes Mal: Taste dich mit leichten Sätzen heran. Richtig ist ein Gewicht, bei dem am Ende noch etwa 3 saubere Wiederholungen möglich wären.")
                : L("Erstes Mal: Beginne ruhig und höre auf, solange die Technik noch sauber ist."))
        }
        let pause = state.lastDay.days(until: day)

        guard exercise.isLoaded else { return repsAdvice(exercise, target: target, state: state, readiness: readiness, pause: pause) }
        guard let last = state.lastSets.compactMap(\.weight).max(), last > 0 else {
            return result(nil, .first, L("Trage diesmal dein Gewicht ein, dann schlägt der Coach das nächste vor."))
        }
        let step = step(for: exercise)
        func lower(by share: Double) -> Double { max(step, min(last - step, (last * (1 - share)).rounded(toStep: step))) }

        if let pain = state.lastDiscomfort, pain == state.lastDay {
            return result(lower(by: 0.15), .down, L("Zuletzt war die Übung unangenehm. Beginne deutlich leichter oder tausche sie aus."))
        }
        if pause > 42 { return result(lower(by: 0.2), .down, L("Lange Pause: Steige etwa 20 % leichter wieder ein.")) }
        if pause > 21 { return result(lower(by: 0.1), .down, L("Nach über drei Wochen Pause beginnst du etwas leichter.")) }
        if readiness <= .reduced { return result(lower(by: 0.05), .down, L("Deine Tagesform spricht für etwas weniger Gewicht.")) }
        if state.lastTechnique == .unsure { return result(lower(by: 0.05), .down, L("Erst die Technik festigen, dann steigern.")) }
        if state.belowStreak >= 2 || (state.lastEffort == .tooHard && state.belowStreak >= 1) {
            return result(lower(by: 0.075), .down, L("Zuletzt hast du den Zielbereich nicht erreicht. Mit etwas weniger Gewicht wird der Satz wieder sauber."))
        }
        let needed = rules.profile.isMinor && state.lastEffort != .tooEasy ? 2 : 1
        if state.topStreak >= needed, state.lastEffort != .tooHard {
            let increase = step / last
            if increase <= rules.maxLoadIncrease { return result(last + step, .up, String(format: L("Alle Sätze am oberen Ende geschafft: %@ mehr."), Fmt.kg(step))) }
            // Der nächste Gewichtssprung ist groß (leichte Kurzhanteln): vorher mehr Wiederholungen sammeln.
            let goal = target.high + 3
            let results = state.lastSets.compactMap(\.reps)
            if !results.isEmpty, results.allSatisfy({ $0 >= goal }) {
                return result(last + step, .up, String(format: L("Du hast genug Reserve gesammelt: %@ mehr, dafür weniger Wiederholungen."), Fmt.kg(step)))
            }
            return result(last, .same, L("Der nächste Gewichtssprung ist groß. Schaffe zuerst einige Wiederholungen mehr."), low: target.high, high: goal)
        }
        if state.topStreak == 1, needed == 2 { return result(last, .same, L("Oberes Ziel geschafft. Bestätige es noch einmal, dann steigerst du.")) }
        return result(last, .same, L("Gleiches Gewicht, versuche in einem Satz eine Wiederholung mehr."))
    }

    private func repsAdvice(_ exercise: Exercise, target: PlannedExercise, state: ExerciseState, readiness: ReadinessLevel, pause: Int) -> LoadAdvice {
        let results = state.lastSets.compactMap { exercise.tracking.usesReps ? $0.reps : $0.seconds }
        let best = results.max() ?? target.low
        let weight = state.lastSets.compactMap(\.weight).max()
        if exercise.tracking == .minutes {
            return LoadAdvice(weight: nil, low: target.low, high: target.high, change: .same, reason: String(format: L("Zuletzt %@. Ein Tempo, bei dem du noch sprechen kannst, reicht völlig."), Fmt.minutes(max(1, best / 60))))
        }
        if exercise.type == .mobility { return LoadAdvice(weight: nil, low: target.low, high: target.high, change: .same, reason: L("Ruhig atmen und nur so weit gehen, bis es leicht zieht.")) }
        if pause > 21 { return LoadAdvice(weight: weight, low: max(1, target.low * 4 / 5), high: target.low, change: .down, reason: L("Nach längerer Pause beginnst du mit weniger.")) }
        if readiness <= .reduced { return LoadAdvice(weight: weight, low: max(1, target.low * 4 / 5), high: target.low, change: .down, reason: L("Heute reicht das untere Ende des Bereichs.")) }
        if state.topStreak >= 2 {
            let reason = if let harder = exercise.harder.flatMap({ library?[$0] }), Suitability.isAllowed(harder, for: rules.profile) {
                String(format: L("Du beherrschst diese Stufe. Der nächste Schritt: %@."), harder.name)
            } else if exercise.tracking == .assistedReps {
                L("Du schaffst das obere Ende sicher. Nimm etwas weniger Unterstützung.")
            } else if exercise.tracking.usesReps {
                L("Du schaffst das obere Ende sicher. Senke langsamer ab, etwa 3 Sekunden, oder nimm etwas Zusatzgewicht.")
            } else {
                L("Du schaffst das obere Ende sicher. Halte mit mehr Spannung oder häng 10 Sekunden an.")
            }
            return LoadAdvice(weight: weight, low: target.low, high: target.high, change: .up, reason: reason)
        }
        let unit = exercise.tracking.usesReps ? L("Wiederholungen") : L("Sekunden")
        let extra = exercise.tracking.usesReps ? 1 : 5
        let goal = min(target.high, best + extra)
        return LoadAdvice(weight: weight, low: min(target.low, goal), high: max(goal, target.low), change: best < target.high ? .up : .same,
                          reason: String(format: L("Zuletzt %d %@. Dein nächstes Ziel: %d."), best, unit, goal))
    }

    /// Aufwärmsätze vor schweren Grundübungen.
    public func warmupSets(for exercise: Exercise, workWeight: Double?) -> [LoggedSet] {
        guard exercise.type == .compound, exercise.tracking == .weightReps, let work = workWeight else { return [] }
        let step = step(for: exercise)
        let bar = exercise.allEquipment.contains(.barbell) ? settings.barWeight : 0
        guard work >= max(30, bar + 10) else { return [] }
        let plan: [(Double, Int)] = work >= 60 ? [(0.45, 8), (0.65, 5), (0.82, 3)] : [(0.5, 8), (0.75, 4)]
        var seen: Set<Double> = []
        return plan.compactMap { share, reps in
            let weight = max(bar, (work * share).rounded(toStep: step))
            guard weight < work, seen.insert(weight).inserted else { return nil }
            return LoggedSet(kind: .warmup, weight: weight, reps: reps)
        }
    }
}

/// Welche Scheiben auf eine Seite der Hantel gehören.
public enum PlateCalculator {
    public static func perSide(total: Double, bar: Double, available: [Double]) -> (plates: [Double], rest: Double) {
        var side = max(0, (total - bar) / 2)
        var plates: [Double] = []
        for plate in available.sorted(by: >) {
            while side >= plate - 0.001, plates.count < 12 {
                plates.append(plate)
                side -= plate
            }
        }
        return (plates, side < 0.01 ? 0 : side * 2)
    }
}
