import Foundation

/// Fachliche Leitplanken nach Alter und Level. Alle Obergrenzen gelten auch dann, wenn der
/// Nutzer mehr einstellt; der Plan begründet das. Quellen: docs/COACH.md.
public struct TrainingRules: Sendable {
    public let profile: UserProfile

    public init(_ profile: UserProfile) { self.profile = profile }

    private var band: AgeBand { profile.ageBand }

    /// Höchstzahl an Krafteinheiten pro Woche.
    public var maxStrengthDays: Int {
        switch band {
        case .child: 3
        case .youth: 4
        case .senior: profile.level == .beginner ? 3 : 4
        case .adult, .unknown: profile.level == .beginner ? 4 : (profile.level == .intermediate ? 5 : 6)
        }
    }

    /// Wiederholungen in Reserve am Satzende.
    public var reserve: Int {
        switch band {
        case .child, .youth: 3
        case .senior: profile.level == .advanced ? 2 : 3
        case .adult, .unknown: profile.level == .beginner ? 3 : 2
        }
    }

    /// Untergrenze für Wiederholungen: Jugendliche trainieren mit moderaten Lasten.
    public var minReps: Int {
        switch band {
        case .child: 10
        case .youth: 8
        case .senior: 8
        case .adult: profile.level == .beginner ? 8 : 4
        case .unknown: profile.level == .advanced ? 5 : 8
        }
    }

    public var mainSets: Int {
        if band.isMinor { return band == .child ? 2 : 3 }
        return profile.level == .advanced ? 4 : 3
    }

    public var accessorySets: Int { band.isMinor || profile.level == .beginner ? 2 : 3 }
    public var maxSetsPerExercise: Int { band.isMinor ? 3 : (profile.level == .advanced ? 5 : 4) }

    /// Unter 18 gelten die Leitplanken auch für selbst bearbeitete, ältere oder abgeglichene Pläne:
    /// keine Maximalversuche, keine Sätze bis zum Versagen.
    public func limited(_ planned: PlannedExercise, for exercise: Exercise) -> PlannedExercise {
        guard band.isMinor else { return planned }
        var result = planned
        result.sets = min(result.sets, maxSetsPerExercise)
        if exercise.tracking == .weightReps {
            result.low = max(result.low, minReps)
            result.high = max(result.high, result.low)
        }
        if exercise.tracking.usesReps { result.reserve = max(result.reserve, reserve) }
        return result
    }

    /// Größte sinnvolle Steigerung des Arbeitsgewichts auf einmal.
    public var maxLoadIncrease: Double { band.isMinor ? 0.05 : 0.08 }

    public var maxMinutes: Int { band == .child ? 45 : (band == .youth ? 75 : 120) }

    /// Orientierungsbereich für Arbeitssätze pro Woche. Hilfsmuskeln zählen halb.
    public func weeklySets(for muscle: Muscle) -> ClosedRange<Int> {
        let large = muscle.isLarge
        switch band {
        case .child: return large ? 4 ... 8 : 2 ... 6
        case .youth: return large ? (profile.level == .beginner ? 5 ... 10 : 6 ... 12) : 3 ... 9
        case .senior: return large ? 5 ... 11 : 3 ... 8
        case .adult, .unknown:
            switch profile.level {
            case .beginner: return large ? 6 ... 12 : 3 ... 9
            case .intermediate: return large ? 8 ... 16 : 4 ... 12
            case .advanced: return large ? 10 ... 20 : 6 ... 16
            }
        }
    }

    /// Obergrenze für das Können, das eine Übung verlangt.
    public var maxDifficulty: Difficulty {
        switch profile.level {
        case .beginner: .beginner
        case .intermediate: .intermediate
        case .advanced: band == .child ? .intermediate : .advanced
        }
    }

    public var defaultWeekdays: [Int] {
        let wanted = profile.daysPerWeek.clamped(to: 1 ... 6)
        if Set(profile.weekdays).count == wanted { return profile.weekdays.sorted() }
        return Self.weekdays(for: wanted)
    }

    public static func weekdays(for count: Int) -> [Int] {
        switch count {
        case ...1: [3]
        case 2: [1, 4]
        case 3: [1, 3, 5]
        case 4: [1, 2, 4, 5]
        case 5: [1, 2, 3, 5, 6]
        default: [1, 2, 3, 4, 5, 6]
        }
    }
}
