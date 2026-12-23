import Foundation

public struct WeekSummary: Identifiable, Hashable, Sendable {
    public let start: DayKey
    public var sessions = 0
    public var minutes = 0
    public var sets = 0
    public var volume = 0.0
    public var days: Set<DayKey> = []
    public var id: Int { start.value }
}

public struct PersonalRecord: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case weight, reps, duration

        public var title: String {
            switch self {
            case .weight: L("Schwerstes Gewicht")
            case .reps: L("Meiste Wiederholungen")
            case .duration: L("Längste Zeit")
            }
        }
    }

    public let exerciseID: String
    public let kind: Kind
    public let value: Double
    /// Bei Gewicht die zugehörigen Wiederholungen.
    public let reps: Int?
    public let day: DayKey
    public var id: String { "\(exerciseID).\(kind.rawValue)" }

    public var text: String {
        switch kind {
        case .weight: Fmt.kg(value) + (reps.map { " × \($0)" } ?? "")
        case .reps: "\(Int(value)) " + L("Wdh.")
        case .duration: Fmt.seconds(Int(value))
        }
    }
}

public struct SeriesPoint: Identifiable, Hashable, Sendable {
    public let day: DayKey
    public let value: Double
    public var id: Int { day.value }
}

/// Auswertungen über das Trainingsprotokoll. Reine Funktionen, damit sie sich einfach prüfen lassen.
public struct ProgressStats: Sendable {
    let workouts: [WorkoutLog]
    let library: ExerciseLibrary

    public init(workouts: [WorkoutLog], library: ExerciseLibrary) {
        self.workouts = workouts.filter(\.isFinished).sorted { $0.startedAt < $1.startedAt }
        self.library = library
    }

    public var totalSessions: Int { workouts.count }
    public var totalMinutes: Int { workouts.reduce(0) { $0 + $1.minutes } }
    public var totalSets: Int { workouts.reduce(0) { $0 + $1.workSetCount } }

    /// Die letzten `count` Wochen, auch leere, älteste zuerst.
    public func weeks(_ count: Int, until today: DayKey = .today()) -> [WeekSummary] {
        let current = today.startOfWeek()
        var result = (0 ..< count).reversed().map { WeekSummary(start: current.adding(days: -7 * $0)) }
        guard let first = result.first?.start else { return [] }
        for workout in workouts where workout.day >= first && workout.day <= today {
            let index = first.days(until: workout.day.startOfWeek()) / 7
            guard result.indices.contains(index) else { continue }
            result[index].sessions += 1
            result[index].minutes += workout.minutes
            result[index].sets += workout.workSetCount
            result[index].volume += workout.volume
            result[index].days.insert(workout.day)
        }
        return result
    }

    /// Wochen in Folge mit mindestens `goal` Einheiten. Die laufende Woche zählt nur, wenn sie schon erfüllt ist.
    public func weekStreak(goal: Int, until today: DayKey = .today()) -> Int {
        guard let first = workouts.first else { return 0 }
        let span = first.day.startOfWeek().days(until: today.startOfWeek()) / 7 + 1
        var weeks = weeks(span, until: today)
        if let last = weeks.last, last.sessions < goal { weeks.removeLast() }
        return weeks.reversed().prefix { $0.sessions >= goal }.count
    }

    /// Anteil der letzten Wochen, in denen das Wochenziel erreicht wurde.
    public func consistency(goal: Int, weeks count: Int = 8, until today: DayKey = .today()) -> Double? {
        guard let first = workouts.first else { return nil }
        let full = weeks(count + 1, until: today).dropLast().filter { $0.start >= first.day.startOfWeek() }
        guard full.count >= 2 else { return nil }
        return full.map { min(1, Double($0.sessions) / Double(max(goal, 1))) }.mean
    }

    /// Durchschnittliche Pausentage zwischen Einheiten der letzten 8 Wochen.
    public func averageRestDays(until today: DayKey = .today()) -> Double? {
        let days = Set(workouts.map(\.day)).filter { $0.days(until: today) <= 56 }.sorted()
        guard days.count >= 3 else { return nil }
        return zip(days, days.dropFirst()).map { Double($0.days(until: $1) - 1) }.mean
    }

    /// Arbeitssätze je Muskel in einem Zeitraum. Hilfsmuskeln zählen halb.
    public func setsPerMuscle(from start: DayKey, to end: DayKey) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for workout in workouts where workout.day >= start && workout.day <= end {
            for logged in workout.exercises {
                guard let exercise = library[logged.exerciseID], ![.mobility, .cardio].contains(exercise.type) else { continue }
                let sets = Double(logged.workSets.count)
                for muscle in exercise.primary { result[muscle, default: 0] += sets }
                for muscle in exercise.secondary { result[muscle, default: 0] += sets * 0.5 }
            }
        }
        return result
    }

    /// Wie `setsPerMuscle`, aber für Auswertungen: Die Brust zählt als ein Muskel.
    public func volume(from start: DayKey, to end: DayKey) -> [Muscle: Double] {
        TrainingVolume.sets(workouts.filter { $0.day >= start && $0.day <= end }.flatMap(\.exercises).compactMap { logged in library[logged.exerciseID].map { ($0, Double(logged.workSets.count)) } })
    }

    /// Übungen mit Verlauf, die am häufigsten trainierten zuerst.
    public func trackedExercises(minimumSessions: Int = 2) -> [(exercise: Exercise, sessions: Int)] {
        var counts: [String: Int] = [:]
        for workout in workouts { for logged in workout.exercises where !logged.workSets.isEmpty { counts[logged.exerciseID, default: 0] += 1 } }
        return counts.filter { $0.value >= minimumSessions }.compactMap { id, n in library[id].map { ($0, n) } }.sorted { ($1.1, $0.0.name) < ($0.1, $1.0.name) }
    }

    public enum Metric: String, CaseIterable, Sendable, Identifiable {
        case topWeight, reps, volume, duration

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .topWeight: L("Gewicht")
            case .reps: L("Wiederholungen")
            case .volume: L("Bewegte Last")
            case .duration: L("Dauer")
            }
        }
    }

    public static func metrics(for exercise: Exercise) -> [Metric] {
        switch exercise.tracking {
        case .weightReps: [.topWeight, .reps, .volume]
        case .bodyweightReps, .assistedReps: [.reps]
        case .duration, .minutes: [.duration]
        case .weightDuration: [.topWeight, .duration]
        }
    }

    public func series(_ metric: Metric, exerciseID: String) -> [SeriesPoint] {
        var result: [SeriesPoint] = []
        for workout in workouts {
            let sets = workout.exercises.filter { $0.exerciseID == exerciseID }.flatMap(\.workSets)
            guard !sets.isEmpty else { continue }
            let value: Double? = switch metric {
            case .topWeight: sets.compactMap(\.weight).max()
            case .reps: sets.compactMap(\.reps).max().map(Double.init)
            case .volume: sets.reduce(0) { $0 + ($1.weight ?? 0) * Double($1.reps ?? 0) }
            case .duration: sets.compactMap(\.seconds).max().map(Double.init)
            }
            guard let value, value > 0 else { continue }
            if result.last?.day == workout.day { result[result.count - 1] = SeriesPoint(day: workout.day, value: max(value, result.last!.value)) } else { result.append(SeriesPoint(day: workout.day, value: value)) }
        }
        return result
    }

    // MARK: Bestleistungen

    private static func records(in sets: [(LoggedSet, DayKey)], exercise: Exercise) -> [PersonalRecord] {
        var result: [PersonalRecord] = []
        if exercise.tracking == .weightReps || exercise.tracking == .weightDuration,
           let best = sets.filter({ ($0.0.weight ?? 0) > 0 }).max(by: { ($0.0.weight!, $0.0.reps ?? 0) < ($1.0.weight!, $1.0.reps ?? 0) }) {
            result.append(PersonalRecord(exerciseID: exercise.id, kind: .weight, value: best.0.weight!, reps: best.0.reps, day: best.1))
        }
        if exercise.tracking == .bodyweightReps, let best = sets.max(by: { ($0.0.reps ?? 0) < ($1.0.reps ?? 0) }), let reps = best.0.reps, reps > 0 {
            result.append(PersonalRecord(exerciseID: exercise.id, kind: .reps, value: Double(reps), reps: nil, day: best.1))
        }
        if exercise.tracking == .duration || exercise.tracking == .minutes, let best = sets.max(by: { ($0.0.seconds ?? 0) < ($1.0.seconds ?? 0) }), let seconds = best.0.seconds, seconds > 0 {
            result.append(PersonalRecord(exerciseID: exercise.id, kind: .duration, value: Double(seconds), reps: nil, day: best.1))
        }
        return result
    }

    public func records(for exercise: Exercise) -> [PersonalRecord] {
        Self.records(in: workouts.flatMap { workout in workout.exercises.filter { $0.exerciseID == exercise.id }.flatMap { $0.workSets.map { ($0, workout.day) } } }, exercise: exercise)
    }

    /// Bestleistungen, die in dieser Einheit neu erreicht wurden. Das erste Mal zählt nicht als Rekord.
    public func newRecords(in workout: WorkoutLog) -> [PersonalRecord] {
        let before = ProgressStats(workouts: workouts.filter { $0.startedAt < workout.startedAt && $0.id != workout.id }, library: library)
        var result: [PersonalRecord] = []
        for id in Set(workout.exercises.map(\.exerciseID)).sorted() {
            guard let exercise = library[id], exercise.type != .mobility else { continue }
            let now = Self.records(in: workout.exercises.filter { $0.exerciseID == id }.flatMap { $0.workSets.map { ($0, workout.day) } }, exercise: exercise)
            let old = Dictionary(before.records(for: exercise).map { ($0.kind, $0) }, uniquingKeysWith: { a, _ in a })
            for record in now {
                guard let previous = old[record.kind] else { continue }
                if record.value > previous.value || (record.value == previous.value && (record.reps ?? 0) > (previous.reps ?? 0)) { result.append(record) }
            }
        }
        return result
    }

    /// Zuletzt aufgestellte Bestleistungen über alle Übungen.
    public func latestRecords(limit: Int = 6) -> [PersonalRecord] {
        trackedExercises().flatMap { records(for: $0.exercise) }.sorted { ($1.day, $0.id) < ($0.day, $1.id) }.prefix(limit).map { $0 }
    }
}
