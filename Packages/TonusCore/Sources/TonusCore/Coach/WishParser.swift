import Foundation

/// Was sich aus einem frei formulierten Satz für die heutige Einheit ableiten lässt.
public struct SessionWish: Equatable, Sendable {
    public var minutes: Int?
    public var muscles: Set<Muscle> = []
    public var excluded: Set<Muscle> = []
    public var equipment: Set<Equipment>?
    public var limitations: Set<Joint> = []
    public var wantsLighter = false
    public var wantsHarder = false

    public var isEmpty: Bool {
        minutes == nil && muscles.isEmpty && excluded.isEmpty && equipment == nil && limitations.isEmpty && !wantsLighter && !wantsHarder
    }

    /// Verstandene Punkte zur Bestätigung in der Oberfläche.
    public var summary: [String] {
        var parts: [String] = []
        if let minutes { parts.append(Fmt.minutes(minutes)) }
        if !muscles.isEmpty { parts.append([Muscle](muscles).summary) }
        if !excluded.isEmpty { parts.append(L("ohne") + " " + [Muscle](excluded).summary) }
        if let equipment { parts.append(equipment.isEmpty ? L("Ohne Geräte") : L("nur") + " " + Fmt.list(Equipment.allCases.filter(equipment.contains).map(\.title))) }
        if !limitations.isEmpty { parts.append(L("schont") + " " + Fmt.list(Joint.allCases.filter(limitations.contains).map(\.title))) }
        if wantsLighter { parts.append(L("leichter")) }
        if wantsHarder { parts.append(L("fordernder")) }
        return parts
    }
}

/// Versteht einfache deutsche Sätze ohne Internet, z. B. „Nur 25 Minuten, Kurzhanteln, Schulter zwickt“.
public enum WishParser {
    public static func parse(_ text: String) -> SessionWish {
        var wish = SessionWish()
        let clauses = text.lowercased()
            .replacingOccurrences(of: " aber ", with: ",").replacingOccurrences(of: " und ohne ", with: ", ohne ").replacingOccurrences(of: " und nicht ", with: ", nicht ")
            .split(whereSeparator: { ",.;!?\n".contains($0) }).map { String($0).searchFolded }
        wish.minutes = minutes(in: text.searchFolded)
        var gear: Set<Equipment> = []
        var none = false
        for var clause in clauses {
            for phrase in noGear where clause.contains(phrase) {
                none = true
                clause = clause.replacingOccurrences(of: phrase, with: " ")
            }
            let words = Set(clause.split(separator: " ").map(String.init))
            let hurts = painWords.contains { clause.contains($0) }
            let negated = !words.isDisjoint(with: ["ohne", "kein", "keine", "keinen", "nicht", "statt", "auslassen", "weglassen"])
            for (joint, stems) in jointStems where hurts && stems.contains(where: { clause.contains($0) }) { wish.limitations.insert(joint) }
            if hurts, !wish.limitations.isEmpty { continue }
            for (equipment, stems) in gearStems where stems.contains(where: { clause.contains($0) }) && !negated { gear.insert(equipment) }
            for (muscles, stems) in muscleStems where stems.contains(where: { clause.contains($0) }) {
                if negated || clause.contains("muskelkater") { wish.excluded.formUnion(muscles) } else { wish.muscles.formUnion(muscles) }
            }
            if lighter.contains(where: { clause.contains($0) }) { wish.wantsLighter = true }
            if !negated, harder.contains(where: { clause.contains($0) }) { wish.wantsHarder = true }
        }
        wish.muscles.subtract(wish.excluded)
        if none { wish.equipment = [] } else if !gear.isEmpty { wish.equipment = gear }
        if wish.wantsLighter { wish.wantsHarder = false }
        return wish
    }

    /// Wendet den Wunsch auf das Profil an (nur für diese Einheit).
    public static func apply(_ wish: SessionWish, to profile: UserProfile) -> UserProfile {
        var profile = profile
        if let equipment = wish.equipment { profile.equipment = equipment }
        profile.limitations.formUnion(wish.limitations)
        if let minutes = wish.minutes { profile.minutesPerSession = minutes }
        return profile
    }

    private static func minutes(in text: String) -> Int? {
        let words = text.split(separator: " ").map(String.init)
        let numbers = ["zehn": 10, "funfzehn": 15, "zwanzig": 20, "dreissig": 30, "vierzig": 40, "funfundvierzig": 45, "sechzig": 60, "neunzig": 90, "eine": 1, "einer": 1, "zwei": 2]
        for (i, word) in words.enumerated() {
            if word.hasPrefix("halbe") || word == "halben" { return 30 }
            if word.hasPrefix("dreiviertelstunde") { return 45 }
            if word.hasPrefix("viertelstunde") { return 15 }
            if word.hasPrefix("min"), i > 0, let value = Int(words[i - 1]) ?? numbers[words[i - 1]] { return value.clamped(to: 5 ... 180) }
            if word.hasPrefix("stunde") || word == "std" || word == "h", i > 0, let value = Int(words[i - 1]) ?? numbers[words[i - 1]], value <= 3 { return value * 60 }
            let digits = word.prefix(while: \.isNumber)
            if !digits.isEmpty, digits.count < word.count, let value = Int(digits) {
                let unit = word.dropFirst(digits.count)
                if unit.hasPrefix("min") { return value.clamped(to: 5 ... 180) }
                if unit == "h", value <= 3 { return value * 60 }
            }
        }
        return nil
    }

    private static let painWords = ["schmerz", "zwickt", "weh", "tut mir", "verletzt", "gereizt", "zieht", "problem", "schonen", "empfindlich", "entzund", "steif"]
    private static let noGear = ["ohne gerat", "keine gerat", "ohne equipment", "nur korpergewicht", "eigenes korpergewicht", "eigenem korpergewicht", "ohne gewicht", "keine gewichte"]
    private static let lighter = ["leicht", "mude", "erschopft", "kaputt", "schlapp", "schlecht geschlafen", "wenig geschlafen", "locker", "entspannt", "krank", "platt", "wenig energie", "keine energie"]
    private static let harder = ["hart", "schwer", "intensiv", "fordernd", "voller energie", "viel energie", "topfit", "auspowern"]

    private static let jointStems: [(Joint, [String])] = [
        (.knee, ["knie"]), (.shoulder, ["schulter"]), (.lowerBack, ["rucken", "kreuz", "lendenwirbel", "ischias"]), (.wrist, ["handgelenk"]),
        (.elbow, ["ellbogen", "ellenbogen"]), (.hip, ["hufte", "leiste"]), (.neck, ["nacken", "hals"]), (.ankle, ["sprunggelenk", "knochel", "fuss"]),
    ]
    private static let gearStems: [(Equipment, [String])] = [
        (.dumbbell, ["kurzhantel", "dumbbell"]), (.barbell, ["langhantel", "barbell"]), (.ezBar, ["sz stange", "sz hantel"]), (.kettlebell, ["kettlebell", "kugelhantel"]),
        (.bench, ["hantelbank", "mit bank"]), (.cable, ["kabelzug", "am kabel", "seilzug"]), (.machine, ["maschine"]), (.pullUpBar, ["klimmzugstange"]), (.dipBars, ["barren", "dip station"]),
        (.band, ["band", "theraband"]), (.box, ["box", "stufe"]),
    ]
    private static let muscleStems: [(Set<Muscle>, [String])] = [
        (Set(MuscleGroup.chest.muscles), ["brust"]), ([.deltFront, .deltSide, .deltRear], ["schulter"]), ([.lats, .upperBack], ["rucken", "latissimus", "lat "]), ([.lowerBack], ["unterer rucken", "unteren rucken"]),
        ([.biceps], ["bizeps"]), ([.triceps], ["trizeps"]), ([.biceps, .triceps], ["arme", "armtraining"]), ([.forearms], ["unterarm", "griffkraft"]),
        ([.abs, .obliques, .deepCore], ["bauch", "rumpf", "core", "sixpack"]), ([.quads, .hamstrings, .glutes, .calves], ["beine", "beintag", "unterkorper", "muskelkater in den beinen"]),
        ([.quads], ["quadrizeps", "oberschenkel"]), ([.hamstrings], ["beinbeuger", "beinbizeps"]), ([.glutes], ["gesass", "po ", "hintern", "glutes"]), ([.calves], ["waden"]), ([.traps], ["trapez", "nackenmuskel"]),
        ([.chestMid, .lats, .upperBack, .deltFront, .deltSide, .biceps, .triceps], ["oberkorper"]),
        ([.chestMid, .chestUpper, .deltFront, .deltSide, .triceps], ["push"]), ([.lats, .upperBack, .deltRear, .biceps], ["pull"]), ([.quads, .hamstrings, .glutes, .calves], ["legs"]),
    ]
}
