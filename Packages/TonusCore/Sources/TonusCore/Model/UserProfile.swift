import Foundation

public enum TrainingLevel: Int, CaseIterable, Codable, Sendable, Comparable, Identifiable {
    case beginner = 1, intermediate, advanced

    public var id: Int { rawValue }
    public static func < (a: TrainingLevel, b: TrainingLevel) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .beginner: L("Einstieg")
        case .intermediate: L("Fortgeschritten")
        case .advanced: L("Erfahren")
        }
    }

    public var explanation: String {
        switch self {
        case .beginner: L("Neu dabei oder nach langer Pause zurück")
        case .intermediate: L("Regelmäßig dabei, Grundübungen sitzen")
        case .advanced: L("Seit Jahren strukturiert im Training")
        }
    }
}

public enum TrainingStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case strength, muscle, endurance, calisthenics, conditioning, mobility

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .strength: L("Kraft")
        case .muscle: L("Muskelaufbau")
        case .endurance: L("Kraftausdauer")
        case .calisthenics: L("Eigenes Körpergewicht")
        case .conditioning: L("Kondition")
        case .mobility: L("Beweglichkeit")
        }
    }
}

/// Altersstufe für Plan, Steigerung und Referenzwerte.
public enum AgeBand: String, Codable, Sendable {
    case child, youth, adult, senior, unknown

    public var isMinor: Bool { self == .child || self == .youth }
}

/// Alter mit Stichtag: rechnet sich von selbst weiter.
public struct AgeRecord: Codable, Hashable, Sendable {
    public var years: Int
    public var recordedOn: DayKey

    public init(years: Int, recordedOn: DayKey = .today()) {
        self.years = years
        self.recordedOn = recordedOn
    }

    public func current(on day: DayKey = .today()) -> Int {
        years + max(0, recordedOn.days(until: day)) / 365
    }
}

public enum NutrientReference: String, CaseIterable, Codable, Sendable, Identifiable {
    case neutral, female, male

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .neutral: L("Allgemein")
        case .female: L("Weiblich")
        case .male: L("Männlich")
        }
    }
}

public struct UserProfile: Codable, Equatable, Sendable {
    public var name: String = ""
    public var age: AgeRecord?
    public var heightCm: Double?
    public var weightKg: Double?
    public var level: TrainingLevel = .beginner
    /// Trainingserfahrung in Monaten, sofern angegeben.
    public var experienceMonths: Int?
    public var minutesPerSession: Int = 45
    public var daysPerWeek: Int = 3
    /// Bevorzugte Wochentage, Montag = 1.
    public var weekdays: [Int] = [1, 3, 5]
    public var equipment: Set<Equipment> = []
    public var styles: Set<TrainingStyle> = [.muscle]
    public var limitations: Set<Joint> = []
    public var avoidedExercises: Set<String> = []
    public var nutrientReference: NutrientReference = .neutral

    public init() {}

    public var ageYears: Int? { age?.current() }

    public var ageBand: AgeBand {
        guard let years = ageYears else { return .unknown }
        switch years {
        case ..<14: return .child
        case 14 ..< 18: return .youth
        case 18 ..< 60: return .adult
        default: return .senior
        }
    }

    public var isMinor: Bool { ageBand.isMinor }

    /// Level, nach dem der Coach plant. Eine kurze Trainingszeit begrenzt das gewählte Level: fortgeschritten ab etwa
    /// sechs Monaten, erfahren erst nach Jahren (Einteilung nach ACSM 2009). Ohne Angabe gilt das gewählte Level.
    public var planningLevel: TrainingLevel {
        guard let months = experienceMonths else { return level }
        return min(level, months < 6 ? .beginner : (months < 24 ? .intermediate : .advanced))
    }

    /// Übernimmt ein höheres Level samt der Trainingszeit, die es voraussetzt.
    public mutating func raise(to new: TrainingLevel) {
        level = max(level, new)
        if let months = experienceMonths { experienceMonths = max(months, new == .advanced ? 24 : (new == .intermediate ? 6 : 0)) }
    }

    /// Größe in Metern, sofern plausibel.
    var heightMeters: Double? { heightCm.flatMap { (100 ... 230).contains($0) ? $0 / 100 : nil } }
}
