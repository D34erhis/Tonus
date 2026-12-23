import Foundation

public struct CapacityPoint: Hashable, Sendable {
    public let day: DayKey
    /// Aus den besten Sätzen der Einheit berechnet.
    public let observed: Double
    /// Geglättete Einschätzung.
    public let estimate: Double
}

/// Was der Coach über eine Übung gelernt hat.
public struct ExerciseState: Sendable {
    public internal(set) var sessions = 0
    public internal(set) var lastDay: DayKey
    /// Geschätzte Leistungsfähigkeit: kg auf eine Wiederholung gerechnet, Wiederholungen oder Sekunden.
    public internal(set) var capacity: Double
    /// Unsicherheit der Schätzung (Standardabweichung, relativ).
    public internal(set) var uncertainty: Double
    public internal(set) var points: [CapacityPoint] = []
    public internal(set) var lastSets: [LoggedSet] = []
    public internal(set) var lastTarget: PlannedExercise?
    public internal(set) var lastEffort: EffortFeedback?
    public internal(set) var lastTechnique: TechniqueFeedback?
    public internal(set) var lastDiscomfort: DayKey?
    /// Aufeinanderfolgende Einheiten, in denen alle Sätze das obere Ziel erreichten.
    public internal(set) var topStreak = 0
    /// Aufeinanderfolgende Einheiten unterhalb des Zielbereichs.
    public internal(set) var belowStreak = 0
    public internal(set) var hardStreak = 0
    /// Wie oft die Übung geplant war und wie oft sie dabei ausgetauscht wurde.
    public internal(set) var offered = 0
    public internal(set) var swapped = 0

    /// 0 = wird meist ausgetauscht, 1 = wird immer gemacht. Ohne Daten 0,5.
    public var preference: Double { (Double(offered - swapped) + 1) / (Double(offered) + 2) }

    /// Relative Veränderung pro Woche (robuste Steigung), sobald genug Einheiten vorliegen.
    public var weeklyTrend: Double? {
        let recent = points.suffix(10).filter { $0.day.days(until: lastDay) <= 84 && $0.observed > 0 }
        guard recent.count >= 4, let first = recent.first, first.day.days(until: lastDay) >= 14 else { return nil }
        var slopes: [Double] = []
        for i in recent.indices {
            for j in recent.indices where j > i {
                let days = recent[i].day.days(until: recent[j].day)
                if days > 0 { slopes.append((log(recent[j].observed) - log(recent[i].observed)) / Double(days) * 7) }
            }
        }
        return slopes.median
    }
}

public enum RecoveryState: Int, Comparable, Sendable {
    case fresh, recovering, loaded

    public static func < (a: RecoveryState, b: RecoveryState) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .fresh: L("Bereit")
        case .recovering: L("Erholt sich noch")
        case .loaded: L("Zuletzt stark belastet")
        }
    }
}

/// Lernendes Modell: wird jederzeit vollständig aus dem Trainingsprotokoll berechnet.
/// Dadurch ist jede Einschätzung nachvollziehbar und nach Änderungen am Protokoll sofort richtig.
public struct CoachModel: Sendable {
    public private(set) var exercises: [String: ExerciseState] = [:]
    /// Persönliche Anpassung der Erholungszeit je Muskel (1 = Ausgangswert).
    public private(set) var recoveryFactor: [Muscle: Double] = [:]
    public private(set) var lastTrained: [Muscle: DayKey] = [:]
    private var fatigue: [Muscle: (value: Double, at: Date)] = [:]
    private var sessionStrain: [(date: Date, value: Double)] = []
    private let band: AgeBand

    private static let processNoise = 0.006 * 0.006
    private static let learningRate = 0.05

    public init(workouts: [WorkoutLog], library: ExerciseLibrary, profile: UserProfile) {
        band = profile.ageBand
        for workout in workouts.filter(\.isFinished).sorted(by: { $0.startedAt < $1.startedAt }) {
            absorb(workout, library: library, bodyweight: profile.weightKg)
        }
    }

    // MARK: Leistungsfähigkeit

    /// Leistungsfähigkeit aus einem Satz. Gewicht: Formel nach Epley, um die Reserve ergänzt.
    public static func capacity(of set: LoggedSet, tracking: TrackingMode, bodyweight: Double?) -> Double? {
        let reserve = Double(min(set.reserve ?? 2, 5))
        switch tracking {
        case .weightReps:
            guard let weight = set.weight, weight > 0, let reps = set.reps, reps > 0 else { return nil }
            return weight * (1 + min(Double(reps) + reserve, 20) / 30)
        case .bodyweightReps:
            guard let reps = set.reps, reps > 0 else { return nil }
            return (Double(reps) + reserve) * (1 + max(0, set.weight ?? 0) / ((bodyweight ?? 70) * 0.65))
        case .assistedReps:
            guard let reps = set.reps, reps > 0 else { return nil }
            return (Double(reps) + reserve) * max(0.2, 1 - max(0, set.weight ?? 0) / (bodyweight ?? 70))
        case .duration, .minutes:
            guard let seconds = set.seconds, seconds > 0 else { return nil }
            return Double(seconds)
        case .weightDuration:
            guard let seconds = set.seconds, seconds > 0 else { return nil }
            return Double(seconds) * max(1, set.weight ?? 1)
        }
    }

    static func sessionCapacity(_ sets: [LoggedSet], tracking: TrackingMode, bodyweight: Double?) -> Double? {
        Array(sets.compactMap { capacity(of: $0, tracking: tracking, bodyweight: bodyweight) }.sorted(by: >).prefix(2)).mean
    }

    // MARK: Lernen

    private mutating func absorb(_ workout: WorkoutLog, library: ExerciseLibrary, bodyweight: Double?) {
        let end = workout.endedAt ?? workout.startedAt
        var stimulus: [Muscle: Double] = [:]
        for logged in workout.exercises {
            if let original = logged.swappedFrom {
                exercises[original, default: ExerciseState(lastDay: workout.day, capacity: 0, uncertainty: 1)].offered += 1
                exercises[original]?.swapped += 1
            }
            guard let exercise = library[logged.exerciseID] else { continue }
            let sets = logged.workSets
            if logged.discomfort { exercises[exercise.id, default: ExerciseState(lastDay: workout.day, capacity: 0, uncertainty: 1)].lastDiscomfort = workout.day }
            guard !sets.isEmpty else { continue }
            learn(exercise, logged: logged, sets: sets, day: workout.day, start: workout.startedAt, bodyweight: bodyweight)
            for (muscle, value) in Self.stimulus(exercise, sets: sets) { stimulus[muscle, default: 0] += value }
        }
        var strain = 0.0
        for (muscle, value) in stimulus {
            fatigue[muscle] = (residual(muscle, at: end) + value, end)
            if value >= 1 { lastTrained[muscle] = workout.day }
            strain += value
        }
        sessionStrain.append((end, strain))
    }

    private mutating func learn(_ exercise: Exercise, logged: LoggedExercise, sets: [LoggedSet], day: DayKey, start: Date, bodyweight: Double?) {
        var state = exercises[exercise.id] ?? ExerciseState(lastDay: day, capacity: 0, uncertainty: 1)
        state.offered += 1
        if let observed = Self.sessionCapacity(sets, tracking: exercise.tracking, bodyweight: bodyweight), observed > 0 {
            let reserveKnown = sets.contains { $0.reserve != nil }
            let noise = pow(exercise.tracking == .weightReps ? (reserveKnown ? 0.035 : 0.05) : 0.09, 2)
            var estimate = observed
            var variance = noise + 0.0025
            if state.sessions > 0, state.capacity > 0 {
                let predicted = log(state.capacity)
                let prior = state.uncertainty * state.uncertainty + Self.processNoise * Double(max(0, state.lastDay.days(until: day)))
                let innovation = log(observed) - predicted
                let gain = prior / (prior + noise)
                estimate = exp(predicted + gain * innovation)
                variance = (1 - gain) * prior
                if state.sessions >= 3 { adaptRecovery(exercise.primary, innovation: innovation, at: start) }
            }
            state.capacity = estimate
            state.uncertainty = variance.squareRoot()
            state.points.append(CapacityPoint(day: day, observed: observed, estimate: estimate))
        }
        if let target = logged.target ?? state.lastTarget, exercise.tracking != .minutes {
            let results = sets.map { exercise.tracking.usesReps ? $0.reps ?? 0 : $0.seconds ?? 0 }
            let enough = sets.count >= min(target.sets, 2)
            let reserveKept = sets.allSatisfy { ($0.reserve ?? target.reserve) >= max(0, target.reserve - 1) }
            state.topStreak = enough && results.allSatisfy({ $0 >= target.high }) && reserveKept ? state.topStreak + 1 : 0
            state.belowStreak = results.filter { $0 < target.low }.count * 2 > results.count ? state.belowStreak + 1 : 0
        }
        state.hardStreak = logged.effort == .tooHard ? state.hardStreak + 1 : 0
        state.sessions += 1
        state.lastDay = day
        state.lastSets = sets
        state.lastTarget = logged.target ?? state.lastTarget
        state.lastEffort = logged.effort
        state.lastTechnique = logged.technique
        exercises[exercise.id] = state
    }

    /// Schwächer als erwartet trotz kurzer Pause: Der Muskel braucht mehr Zeit. Stärker als erwartet: weniger.
    private mutating func adaptRecovery(_ muscles: [Muscle], innovation: Double, at date: Date) {
        for muscle in muscles {
            let load = min(residual(muscle, at: date) / 4, 1)
            guard load > 0.2 else { continue }
            let step = -innovation.clamped(to: -0.1 ... 0.1) / 0.1 * Self.learningRate * load
            recoveryFactor[muscle] = ((recoveryFactor[muscle] ?? 1) + step).clamped(to: 0.75 ... 1.5)
        }
    }

    // MARK: Belastung und Erholung

    /// Belastungsreiz je Muskel: Hauptmuskel 1, Hilfsmuskel 0,45, benachbarte Region 0,35 pro Satz.
    static func stimulus(_ exercise: Exercise, sets: [LoggedSet]) -> [Muscle: Double] {
        let type: Double = switch exercise.type {
        case .compound: 1.1
        case .isolation: 0.9
        case .plyo, .conditioning: 0.8
        case .stability: 0.6
        case .cardio: 0
        case .mobility: 0
        }
        var perSet = 0.0
        for set in sets {
            let effort: Double = switch set.reserve ?? 2 {
            case ...0: 1.3
            case 1: 1.15
            case 2: 1
            case 3: 0.85
            default: 0.65
            }
            perSet += effort
        }
        if exercise.type == .cardio {
            // Ausdauer: 10 Minuten entsprechen etwa einem leichten Satz.
            perSet = Double(sets.reduce(0) { $0 + ($1.seconds ?? 0) }) / 600
        }
        let base = exercise.type == .cardio ? perSet * 0.6 : perSet * type
        guard base > 0 else { return [:] }
        var result: [Muscle: Double] = [:]
        for muscle in exercise.primary {
            result[muscle, default: 0] += base
            if muscle.group == .chest {
                for sibling in MuscleGroup.chest.muscles where sibling != muscle && !exercise.allMuscles.contains(sibling) { result[sibling, default: 0] += base * 0.35 }
            }
        }
        for muscle in exercise.secondary { result[muscle, default: 0] += base * 0.45 }
        return result
    }

    /// Angenommene Halbwertszeit der Belastung in Stunden.
    func halfLife(_ muscle: Muscle) -> Double {
        let base: Double = muscle.isLarge || muscle == .lowerBack ? 30 : 23
        let age: Double = band == .senior ? 1.25 : 1
        return base * age * (recoveryFactor[muscle] ?? 1)
    }

    func residual(_ muscle: Muscle, at date: Date) -> Double {
        guard let entry = fatigue[muscle] else { return 0 }
        let hours = max(0, date.timeIntervalSince(entry.at) / 3600)
        return entry.value * pow(0.5, hours / halfLife(muscle))
    }

    /// Grobe Einordnung aus dem Protokoll, keine Messung.
    public func recovery(of muscle: Muscle, at date: Date = Date()) -> RecoveryState {
        let value = residual(muscle, at: date)
        return value >= 3.2 ? .loaded : (value >= 1.3 ? .recovering : .fresh)
    }

    /// Ungefähre Spanne in Tagen, bis der Muskel wieder als bereit gilt.
    public func daysUntilFresh(_ muscle: Muscle, at date: Date = Date()) -> ClosedRange<Int>? {
        let value = residual(muscle, at: date)
        guard value >= 1.3 else { return nil }
        let days = halfLife(muscle) * log2(value / 1.3) / 24
        return max(0, Int(days.rounded(.down))) ... max(1, Int((days * 1.35).rounded(.up)))
    }

    /// Belastung der letzten 7 Tage im Verhältnis zum Durchschnitt der letzten 4 Wochen.
    public func loadRatio(at date: Date = Date()) -> Double? {
        func sum(_ days: Double) -> Double { sessionStrain.filter { $0.date > date.addingTimeInterval(-days * 86_400) && $0.date <= date }.reduce(0) { $0 + $1.value } }
        guard let first = sessionStrain.first?.date, date.timeIntervalSince(first) >= 21 * 86_400 else { return nil }
        let chronic = sum(28) / 4
        return chronic > 3 ? sum(7) / chronic : nil
    }
}

// MARK: - Tagesform

public enum ReadinessLevel: Int, Comparable, Sendable {
    case low, reduced, normal, high

    public static func < (a: ReadinessLevel, b: ReadinessLevel) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .low: L("Heute besser Pause")
        case .reduced: L("Heute etwas leichter")
        case .normal: L("Normal belastbar")
        case .high: L("Gut erholt")
        }
    }
}

public struct Readiness: Sendable {
    public let level: ReadinessLevel
    public let reasons: [String]
}

public extension CoachModel {
    /// Einschätzung aus eigener Angabe, Schlaf und Protokoll.
    func readiness(check: ReadinessCheck?, sleepHours: Double?, focus: [Muscle], at date: Date = Date()) -> Readiness {
        var score = 0.0
        var reasons: [String] = []
        if let check {
            score += Double(check.energy - 3) * 0.9 + Double(check.sleep - 3) * 0.6 + Double(check.freshness - 3) * 0.7
            if check.energy <= 2 { reasons.append(L("Du fühlst dich wenig energiegeladen.")) }
            if check.freshness <= 2 { reasons.append(L("Du spürst noch Muskelkater.")) }
            if check.sleep <= 2, sleepHours == nil { reasons.append(L("Du hast schlecht geschlafen.")) }
        }
        if let hours = sleepHours {
            let need: Double = band.isMinor ? 8 : 7
            if hours < need - 2 { score -= 1.6; reasons.append(L("Die letzte Nacht war sehr kurz.")) } else if hours < need - 0.75 { score -= 0.8; reasons.append(L("Die letzte Nacht war etwas kurz.")) } else { score += 0.4 }
        }
        let loaded = focus.filter { recovery(of: $0, at: date) == .loaded }
        if !loaded.isEmpty {
            score -= 0.7 + 0.3 * Double(min(loaded.count, 4))
            reasons.append(String(format: L("%@ wurde zuletzt stark belastet."), Fmt.list(loaded.prefix(3).map(\.title))))
        }
        if let ratio = loadRatio(at: date), ratio > 1.5 {
            score -= 0.8
            reasons.append(L("Du hast in den letzten 7 Tagen deutlich mehr trainiert als sonst."))
        }
        let level: ReadinessLevel = score <= -3.2 ? .low : (score <= -1.2 ? .reduced : (score >= 1.4 ? .high : .normal))
        if reasons.isEmpty { reasons.append(L("Nichts spricht gegen dein geplantes Training.")) }
        return Readiness(level: level, reasons: reasons)
    }
}
