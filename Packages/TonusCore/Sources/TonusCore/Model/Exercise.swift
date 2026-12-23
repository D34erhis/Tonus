import Foundation

public enum Equipment: String, CaseIterable, Codable, Sendable, Identifiable {
    case none, dumbbell, barbell, ezBar, kettlebell, bench, rack, cable, machine, pullUpBar, dipBars, band, box, wheel

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: L("Ohne Geräte")
        case .dumbbell: L("Kurzhanteln")
        case .barbell: L("Langhantel")
        case .ezBar: L("SZ-Stange")
        case .kettlebell: L("Kettlebell")
        case .bench: L("Hantelbank")
        case .rack: L("Hantelständer")
        case .cable: L("Kabelzug")
        case .machine: L("Maschinen")
        case .pullUpBar: L("Klimmzugstange")
        case .dipBars: L("Dip-Barren")
        case .band: L("Widerstandsband")
        case .box: L("Box oder Stufe")
        case .wheel: L("Bauchroller")
        }
    }

    /// Alles, was man besitzen kann (ohne „Ohne Geräte“).
    public static var ownable: [Equipment] { allCases.filter { $0 != .none } }

    public static let homeBasics: Set<Equipment> = [.dumbbell, .band, .box]
    public static let gym: Set<Equipment> = Set(ownable)
}

/// Bewegungsmuster: Grundlage für ausgewogene Pläne und passende Alternativen.
public enum MovementPattern: String, CaseIterable, Codable, Sendable {
    case hpush, vpush, hpull, vpull, fly, latraise, frontraise, reardelt, rotator, shrug
    case squat, lunge, hinge, hipext, kneeext, kneeflex, hipabd, hipadd, hipflex, calf
    case curl, triext, wrist
    case antiext, flexion, rotation, lateral, backext, carry
    case conditioning, cardio, mobility

    public var title: String {
        switch self {
        case .hpush: L("Drücken nach vorn")
        case .vpush: L("Drücken nach oben")
        case .hpull: L("Rudern")
        case .vpull: L("Ziehen von oben")
        case .fly: L("Arme zusammenführen")
        case .latraise: L("Seitheben")
        case .frontraise: L("Frontheben")
        case .reardelt: L("Hintere Schulter")
        case .rotator: L("Schulterrotation")
        case .shrug: L("Schulterheben")
        case .squat: L("Kniebeuge")
        case .lunge: L("Einbeinige Bewegung")
        case .hinge: L("Hüftbeuge")
        case .hipext: L("Hüftstreckung")
        case .kneeext: L("Kniestreckung")
        case .kneeflex: L("Kniebeugung")
        case .hipabd: L("Bein nach außen")
        case .hipadd: L("Bein nach innen")
        case .hipflex: L("Hüftbeugung")
        case .calf: L("Waden")
        case .curl: L("Ellbogen beugen")
        case .triext: L("Ellbogen strecken")
        case .wrist: L("Handgelenk")
        case .antiext: L("Rumpf stabil halten")
        case .flexion: L("Rumpf beugen")
        case .rotation: L("Rumpf drehen")
        case .lateral: L("Rumpf seitlich")
        case .backext: L("Rücken strecken")
        case .carry: L("Tragen")
        case .conditioning: L("Kondition")
        case .cardio: L("Ausdauer")
        case .mobility: L("Beweglichkeit")
        }
    }

    var isPush: Bool { [.hpush, .vpush, .fly].contains(self) }
    var isPull: Bool { [.hpull, .vpull, .reardelt].contains(self) }
}

public enum ExerciseType: String, CaseIterable, Codable, Sendable, Identifiable {
    case compound, isolation, stability, plyo, conditioning, cardio, mobility

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .compound: L("Grundübung")
        case .isolation: L("Einzelner Muskel")
        case .stability: L("Stabilität")
        case .plyo: L("Schnellkraft")
        case .conditioning: L("Kondition")
        case .cardio: L("Ausdauer")
        case .mobility: L("Beweglichkeit")
        }
    }
}

public enum Difficulty: Int, CaseIterable, Codable, Sendable, Comparable, Identifiable {
    case beginner = 1, intermediate, advanced

    public var id: Int { rawValue }
    public static func < (a: Difficulty, b: Difficulty) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .beginner: L("Einstieg")
        case .intermediate: L("Mittel")
        case .advanced: L("Anspruchsvoll")
        }
    }
}

/// Was beim Protokollieren erfasst wird.
public enum TrackingMode: String, Codable, Sendable {
    case weightReps = "w"
    case bodyweightReps = "b"
    case assistedReps = "a"
    case duration = "t"
    case weightDuration = "c"
    case minutes = "m"

    public var usesWeight: Bool { self == .weightReps || self == .assistedReps || self == .weightDuration }
    public var usesReps: Bool { self == .weightReps || self == .bodyweightReps || self == .assistedReps }
    public var usesTime: Bool { !usesReps }
}

/// Gelenke, für die sich Einschränkungen angeben lassen.
public enum Joint: String, CaseIterable, Codable, Sendable, Identifiable {
    case knee = "kn", shoulder = "sh", lowerBack = "lb", wrist = "wr", elbow = "el", hip = "hi", neck = "ne", ankle = "an"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .knee: L("Knie")
        case .shoulder: L("Schulter")
        case .lowerBack: L("Unterer Rücken")
        case .wrist: L("Handgelenk")
        case .elbow: L("Ellbogen")
        case .hip: L("Hüfte")
        case .neck: L("Nacken")
        case .ankle: L("Sprunggelenk")
        }
    }
}

/// Eignung für unter 18-Jährige im automatischen Plan.
public enum YouthSuitability: String, Codable, Sendable {
    case good = "g"
    /// Nur mit Technikfokus und leichtem Gewicht.
    case technique = "t"
    /// Wird nicht automatisch vorgeschlagen.
    case later = "l"
}

public struct Mistake: Codable, Hashable, Sendable {
    public let error: String
    public let fix: String
}

public struct Exercise: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let aka: [String]
    public let pattern: MovementPattern
    public let type: ExerciseType
    public let region: BodyRegion
    public let difficulty: Difficulty
    /// Jede innere Liste ist eine vollständige Ausrüstungsvariante; eine davon genügt.
    public let equipment: [[Equipment]]
    public let primary: [Muscle]
    public let secondary: [Muscle]
    public let tracking: TrackingMode
    public let unilateral: Bool
    /// Belastung der Gelenke, 1 = gering bis 3 = hoch.
    public let stress: [String: Int]
    public let youth: YouthSuitability
    public let easier: String?
    public let harder: String?
    /// Üblicher Bereich in Wiederholungen, Sekunden oder Minuten (je nach Erfassung).
    public let rangeLow: Int
    public let rangeHigh: Int
    public let rest: Int
    public let summary: String
    public let steps: [String]
    public let cue: String
    public let breathing: String
    public let mistakes: [Mistake]
    public let safety: [String]
    /// Vom Nutzer angelegt (nicht Teil der mitgelieferten Datenbank).
    public var isCustom: Bool?

    public static func == (a: Exercise, b: Exercise) -> Bool { a.id == b.id && a.name == b.name }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    public var range: ClosedRange<Int> { rangeLow ... max(rangeLow, rangeHigh) }
    public var allMuscles: [Muscle] { primary + secondary }

    public func stressLevel(_ joint: Joint) -> Int { stress[joint.rawValue] ?? 0 }

    public func isAvailable(with owned: Set<Equipment>) -> Bool {
        equipment.contains { variant in variant.allSatisfy { $0 == .none || owned.contains($0) } }
    }

    /// Ausrüstung für die Anzeige, z. B. „Kurzhanteln, Hantelbank“.
    public var equipmentTitle: String {
        guard let first = equipment.first else { return Equipment.none.title }
        return first.map(\.title).joined(separator: ", ")
    }

    /// Name ohne den Zusatz in Klammern, etwa „Bankdrücken“ statt „Bankdrücken (Langhantel)“.
    public var shortName: String { name.prefix { $0 != "(" }.trimmingCharacters(in: .whitespaces) }

    public var allEquipment: Set<Equipment> { Set(equipment.flatMap { $0 }) }

    /// Mit Gewichten geladen (für Gewichtsvorschläge).
    public var isLoaded: Bool { tracking == .weightReps || tracking == .weightDuration }

    public init(
        id: String, name: String, aka: [String] = [], pattern: MovementPattern, type: ExerciseType, region: BodyRegion,
        difficulty: Difficulty = .beginner, equipment: [[Equipment]] = [[.none]], primary: [Muscle], secondary: [Muscle] = [],
        tracking: TrackingMode = .weightReps, unilateral: Bool = false, stress: [String: Int] = [:], youth: YouthSuitability = .good,
        easier: String? = nil, harder: String? = nil, range: ClosedRange<Int> = 8 ... 12, rest: Int = 90, summary: String = "",
        steps: [String] = [], cue: String = "", breathing: String = "", mistakes: [Mistake] = [], safety: [String] = [], isCustom: Bool? = nil
    ) {
        self.id = id; self.name = name; self.aka = aka; self.pattern = pattern; self.type = type; self.region = region
        self.difficulty = difficulty; self.equipment = equipment; self.primary = primary; self.secondary = secondary
        self.tracking = tracking; self.unilateral = unilateral; self.stress = stress; self.youth = youth
        self.easier = easier; self.harder = harder; rangeLow = range.lowerBound; rangeHigh = range.upperBound; self.rest = rest
        self.summary = summary; self.steps = steps; self.cue = cue; self.breathing = breathing; self.mistakes = mistakes
        self.safety = safety; self.isCustom = isCustom
    }
}
