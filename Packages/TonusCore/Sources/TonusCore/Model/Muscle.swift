import Foundation

/// Muskelregionen, die sich auf der Körperkarte einzeln wählen lassen.
public enum Muscle: String, CaseIterable, Codable, Sendable, Identifiable {
    case chestUpper, chestMid, chestLower
    case deltFront, deltSide, deltRear
    case traps, lats, upperBack, lowerBack
    case biceps, triceps, forearms, wrists
    case abs, obliques, deepCore
    case quads, hamstrings, glutes, calves, adductors, abductors, hipFlexors

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .chestUpper: L("Obere Brust")
        case .chestMid: L("Mittlere Brust")
        case .chestLower: L("Untere Brust")
        case .deltFront: L("Vordere Schulter")
        case .deltSide: L("Seitliche Schulter")
        case .deltRear: L("Hintere Schulter")
        case .traps: L("Trapezmuskel")
        case .lats: L("Latissimus")
        case .upperBack: L("Oberer Rücken")
        case .lowerBack: L("Unterer Rücken")
        case .biceps: L("Bizeps")
        case .triceps: L("Trizeps")
        case .forearms: L("Unterarme")
        case .wrists: L("Handgelenke")
        case .abs: L("Gerader Bauch")
        case .obliques: L("Schräger Bauch")
        case .deepCore: L("Tiefe Rumpfmuskulatur")
        case .quads: L("Quadrizeps")
        case .hamstrings: L("Beinbeuger")
        case .glutes: L("Gesäß")
        case .calves: L("Waden")
        case .adductors: L("Adduktoren")
        case .abductors: L("Abduktoren")
        case .hipFlexors: L("Hüftbeuger")
        }
    }

    /// Kurzer Satz, wofür der Muskel zuständig ist (Infokarte der Körperkarte).
    public var role: String {
        switch self {
        case .chestUpper: L("Hebt den Arm nach vorn oben, aktiv beim Schrägdrücken.")
        case .chestMid: L("Führt die Arme vor dem Körper zusammen und drückt nach vorn.")
        case .chestLower: L("Drückt nach vorn unten, zum Beispiel bei Dips.")
        case .deltFront: L("Hebt den Arm nach vorn und hilft bei allen Druckübungen.")
        case .deltSide: L("Hebt den Arm zur Seite.")
        case .deltRear: L("Zieht den Arm nach hinten und stabilisiert das Schultergelenk.")
        case .traps: L("Bewegt und stabilisiert die Schulterblätter und den Nacken.")
        case .lats: L("Zieht den Oberarm an den Körper, der größte Zugmuskel.")
        case .upperBack: L("Zieht die Schulterblätter zusammen und richtet auf.")
        case .lowerBack: L("Hält die Wirbelsäule beim Heben und Tragen stabil.")
        case .biceps: L("Beugt den Ellbogen und dreht die Handfläche nach oben.")
        case .triceps: L("Streckt den Ellbogen, der größte Muskel am Oberarm.")
        case .forearms: L("Sorgt für Griffkraft und bewegt die Finger.")
        case .wrists: L("Stabilisiert die Hand beim Stützen, Drücken und Greifen.")
        case .abs: L("Beugt den Rumpf und verhindert ein Hohlkreuz.")
        case .obliques: L("Dreht und neigt den Rumpf zur Seite.")
        case .deepCore: L("Spannt sich wie ein Korsett um die Körpermitte.")
        case .quads: L("Streckt das Knie, wichtig beim Aufstehen und Springen.")
        case .hamstrings: L("Beugt das Knie und streckt die Hüfte.")
        case .glutes: L("Streckt die Hüfte, der kräftigste Muskel des Körpers.")
        case .calves: L("Drückt den Fuß ab, bei jedem Schritt und Sprung.")
        case .adductors: L("Zieht das Bein nach innen und stabilisiert die Hüfte.")
        case .abductors: L("Hält das Becken beim Gehen und auf einem Bein gerade.")
        case .hipFlexors: L("Hebt den Oberschenkel nach vorn.")
        }
    }

    public var group: MuscleGroup {
        switch self {
        case .chestUpper, .chestMid, .chestLower: .chest
        case .deltFront, .deltSide, .deltRear: .shoulders
        case .traps, .lats, .upperBack, .lowerBack: .back
        case .biceps, .triceps, .forearms, .wrists: .arms
        case .abs, .obliques, .deepCore: .core
        case .quads, .hamstrings, .glutes, .calves, .adductors, .abductors, .hipFlexors: .legs
        }
    }

    /// Große Muskeln vertragen und brauchen mehr Umfang als kleine.
    var isLarge: Bool {
        switch self {
        case .chestMid, .lats, .upperBack, .quads, .hamstrings, .glutes: true
        default: false
        }
    }
}

public enum MuscleGroup: String, CaseIterable, Codable, Sendable, Identifiable {
    case chest, shoulders, back, arms, core, legs

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .chest: L("Brust")
        case .shoulders: L("Schultern")
        case .back: L("Rücken")
        case .arms: L("Arme")
        case .core: L("Bauch und Rumpf")
        case .legs: L("Beine und Hüfte")
        }
    }

    public var muscles: [Muscle] { Muscle.allCases.filter { $0.group == self } }
}

public enum BodyRegion: String, CaseIterable, Codable, Sendable, Identifiable {
    case upper, lower, core, full

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .upper: L("Oberkörper")
        case .lower: L("Unterkörper")
        case .core: L("Rumpf")
        case .full: L("Ganzkörper")
        }
    }
}

public extension Collection where Element == Muscle {
    /// Fasst vollständig enthaltene Gruppen zusammen: „Brust, Trizeps“ statt drei Brustregionen.
    var summary: String {
        let set = Set(self)
        var parts: [String] = []
        for group in MuscleGroup.allCases {
            let inGroup = group.muscles.filter(set.contains)
            if inGroup.isEmpty { continue }
            if inGroup.count == group.muscles.count || (group == .chest && inGroup.count >= 2) || (group == .shoulders && inGroup.count == 3) {
                parts.append(group.title)
            } else {
                parts += inGroup.map(\.title)
            }
        }
        return parts.joined(separator: ", ")
    }
}
