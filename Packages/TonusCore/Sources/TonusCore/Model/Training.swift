import Foundation

public enum SplitKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case automatic, fullBody, upperLower, pushPullLegs, custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .automatic: L("Automatisch")
        case .fullBody: L("Ganzkörper")
        case .upperLower: L("Oberkörper/Unterkörper")
        case .pushPullLegs: L("Push/Pull/Legs")
        case .custom: L("Individuell")
        }
    }

    public var explanation: String {
        switch self {
        case .automatic: L("Der Coach wählt passend zu Tagen, Level und Alter.")
        case .fullBody: L("Jede Einheit trainiert den ganzen Körper.")
        case .upperLower: L("Oberkörper und Unterkörper im Wechsel.")
        case .pushPullLegs: L("Drücken, Ziehen und Beine an getrennten Tagen.")
        case .custom: L("Nur die Muskeln, die du auswählst, sinnvoll verteilt.")
        }
    }
}

public struct PlannedExercise: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var exerciseID: String
    public var sets: Int
    /// Wiederholungen, Sekunden oder Minuten je nach Übung.
    public var low: Int
    public var high: Int
    public var rest: Int
    /// Wiederholungen in Reserve: so viele wären am Satzende noch möglich.
    public var reserve: Int
    /// Übungen mit gleicher Nummer werden im Wechsel ausgeführt.
    public var superset: Int?
    public var note: String?

    public init(id: UUID = UUID(), exerciseID: String, sets: Int, low: Int, high: Int, rest: Int, reserve: Int = 2, superset: Int? = nil, note: String? = nil) {
        self.id = id; self.exerciseID = exerciseID; self.sets = sets; self.low = low; self.high = max(low, high)
        self.rest = rest; self.reserve = reserve; self.superset = superset; self.note = note
    }

    public var targetText: String { low == high ? "\(low)" : "\(low)–\(high)" }
}

public struct PlannedSession: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var focus: [Muscle]
    public var warmup: [PlannedExercise]
    public var exercises: [PlannedExercise]
    public var minutes: Int

    public init(id: UUID = UUID(), name: String, focus: [Muscle], warmup: [PlannedExercise] = [], exercises: [PlannedExercise], minutes: Int) {
        self.id = id; self.name = name; self.focus = focus
        self.warmup = warmup; self.exercises = exercises; self.minutes = minutes
    }

    public var totalSets: Int { exercises.reduce(0) { $0 + $1.sets } }
}

public struct TrainingPlan: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var createdOn: DayKey
    public var split: SplitKind
    public var focus: [Muscle]
    /// Einheiten in fester Reihenfolge. Nach jeder absolvierten Einheit folgt die nächste, auch wenn ein Tag ausfällt.
    public var sessions: [PlannedSession]
    /// Trainingstage, Montag = 1.
    public var weekdays: [Int]
    /// Begründungen des Coaches, warum der Plan so aussieht.
    public var reasons: [String]
    public var isActive: Bool
    public var seed: UInt64?

    public init(id: UUID = UUID(), name: String, createdOn: DayKey = .today(), split: SplitKind, focus: [Muscle] = [], sessions: [PlannedSession], weekdays: [Int], reasons: [String] = [], isActive: Bool = true, seed: UInt64? = nil) {
        self.id = id; self.name = name; self.createdOn = createdOn; self.split = split; self.focus = focus
        self.sessions = sessions; self.weekdays = weekdays; self.reasons = reasons; self.isActive = isActive; self.seed = seed
    }

    /// Nächste Einheit nach der zuletzt absolvierten.
    public func nextSession(after workouts: [WorkoutLog]) -> PlannedSession? {
        let done = workouts.filter { $0.planID == id && $0.isFinished }.max { $0.startedAt < $1.startedAt }
        guard let last = done, let index = sessions.firstIndex(where: { $0.id == last.plannedSessionID }) else { return sessions.first }
        return sessions[(index + 1) % sessions.count]
    }

    /// Nächster Trainingstag ab `day` (einschließlich, wenn dort noch nicht trainiert wurde).
    public func nextTrainingDay(from day: DayKey, trainedToday: Bool) -> DayKey? {
        guard !weekdays.isEmpty else { return nil }
        return (trainedToday ? 1 ... 7 : 0 ... 6).lazy.map { day.adding(days: $0) }.first { weekdays.contains($0.weekday()) }
    }
}

// MARK: - Protokoll

public enum SetKind: String, Codable, Sendable { case warmup, work }

public struct LoggedSet: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var kind: SetKind
    /// Gewicht in kg. Bei Körpergewichtsübungen Zusatzgewicht, bei Unterstützung die Entlastung.
    public var weight: Double?
    public var reps: Int?
    /// Sekunden (bei Ausdauer die Gesamtdauer).
    public var seconds: Int?
    public var reserve: Int?
    public var completedAt: Date?

    public init(id: UUID = UUID(), kind: SetKind = .work, weight: Double? = nil, reps: Int? = nil, seconds: Int? = nil, reserve: Int? = nil, completedAt: Date? = nil) {
        self.id = id; self.kind = kind; self.weight = weight; self.reps = reps; self.seconds = seconds
        self.reserve = reserve; self.completedAt = completedAt
    }

    public var isDone: Bool { completedAt != nil }
}

/// Rückmeldung zu einer Übung nach dem letzten Satz.
public enum EffortFeedback: String, CaseIterable, Codable, Sendable, Identifiable {
    case tooEasy, right, tooHard

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .tooEasy: L("Zu leicht")
        case .right: L("Passt")
        case .tooHard: L("Zu schwer")
        }
    }
}

public enum TechniqueFeedback: String, CaseIterable, Codable, Sendable, Identifiable {
    case clean, unsure

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .clean: L("Technik sicher")
        case .unsure: L("Technik unsicher")
        }
    }
}

public struct LoggedExercise: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var exerciseID: String
    public var target: PlannedExercise?
    public var sets: [LoggedSet]
    public var effort: EffortFeedback?
    public var technique: TechniqueFeedback?
    /// Unangenehm im Gelenk: Der Coach schlägt eine Alternative vor.
    public var discomfort: Bool
    public var swappedFrom: String?
    public var note: String?

    public init(id: UUID = UUID(), exerciseID: String, target: PlannedExercise? = nil, sets: [LoggedSet] = [], effort: EffortFeedback? = nil, technique: TechniqueFeedback? = nil, discomfort: Bool = false, swappedFrom: String? = nil, note: String? = nil) {
        self.id = id; self.exerciseID = exerciseID; self.target = target; self.sets = sets; self.effort = effort
        self.technique = technique; self.discomfort = discomfort; self.swappedFrom = swappedFrom; self.note = note
    }

    public var workSets: [LoggedSet] { sets.filter { $0.kind == .work && $0.isDone } }
    public var volume: Double { workSets.reduce(0) { $0 + ($1.weight ?? 0) * Double($1.reps ?? 0) } }
}

/// Kurzer Check vor dem Training, jeweils 1 (schlecht) bis 5 (sehr gut).
public struct ReadinessCheck: Codable, Hashable, Sendable {
    public var energy: Int
    public var sleep: Int
    /// 1 = starker Muskelkater, 5 = keiner.
    public var freshness: Int

    public init(energy: Int = 3, sleep: Int = 3, freshness: Int = 3) {
        self.energy = energy; self.sleep = sleep; self.freshness = freshness
    }
}

public struct WorkoutLog: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var planID: UUID?
    public var plannedSessionID: UUID?
    public var startedAt: Date
    public var endedAt: Date?
    public var readiness: ReadinessCheck?
    public var exercises: [LoggedExercise]
    /// Gesamteindruck 1 (sehr leicht) bis 10 (maximal).
    public var perceivedEffort: Int?
    public var note: String?
    public var healthID: UUID?

    public init(id: UUID = UUID(), title: String, planID: UUID? = nil, plannedSessionID: UUID? = nil, startedAt: Date = Date(), endedAt: Date? = nil, readiness: ReadinessCheck? = nil, exercises: [LoggedExercise] = [], perceivedEffort: Int? = nil, note: String? = nil, healthID: UUID? = nil) {
        self.id = id; self.title = title; self.planID = planID; self.plannedSessionID = plannedSessionID
        self.startedAt = startedAt; self.endedAt = endedAt; self.readiness = readiness; self.exercises = exercises
        self.perceivedEffort = perceivedEffort; self.note = note; self.healthID = healthID
    }

    public var day: DayKey { DayKey(startedAt) }
    public var minutes: Int { max(1, Int(((endedAt ?? Date()).timeIntervalSince(startedAt) / 60).rounded())) }
    public var workSetCount: Int { exercises.reduce(0) { $0 + $1.workSets.count } }
    public var volume: Double { exercises.reduce(0) { $0 + $1.volume } }
    public var isFinished: Bool { endedAt != nil }
}
