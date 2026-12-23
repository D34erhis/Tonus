import Foundation

/// Liest eine abfotografierte Nährwerttabelle (erkannte Textzeilen) und liefert Werte je 100 g oder 100 ml.
public enum LabelParser {
    public struct Result: Equatable, Sendable {
        public var profile: NutrientProfile
        public var isLiquid: Bool
        /// Angaben, die sich widersprechen und geprüft werden sollten.
        public var needsReview: Bool
        public var isUsable: Bool { profile[.kcal] != nil && [Nutrient.fat, .carbs, .protein].filter { profile[$0] != nil }.count >= 2 }
    }

    private static let rows: [(Nutrient, [String])] = [
        (.satFat, ["gesattigt", "saturate", "gesaettigt"]), (.monoFat, ["einfach unges", "monounsat"]), (.polyFat, ["mehrfach unges", "polyunsat"]),
        (.sugar, ["zucker", "sugar", "sucres"]), (.polyols, ["mehrwertige alkohole", "polyol"]), (.starch, ["starke", "starch"]),
        (.fiber, ["ballaststoff", "fibre", "fiber"]), (.carbs, ["kohlenhydrat", "carbohydrate", "glucides"]), (.protein, ["eiweiss", "protein", "eiwei"]),
        (.salt, ["salz", "salt "]), (.fat, ["fett", "fat"]),
        (.calcium, ["calcium", "kalzium"]), (.magnesium, ["magnesium"]), (.iron, ["eisen", "iron"]), (.zinc, ["zink", "zinc"]), (.iodine, ["jod", "iod"]), (.potassium, ["kalium", "potassium"]),
        (.vitB12, ["vitamin b12"]), (.vitB6, ["vitamin b6"]), (.vitB1, ["thiamin", "vitamin b1 "]), (.vitB2, ["riboflavin", "vitamin b2"]), (.vitC, ["vitamin c"]), (.vitD, ["vitamin d"]), (.vitE, ["vitamin e"]),
        (.folate, ["folsaure", "folat"]), (.niacin, ["niacin"]), (.biotin, ["biotin"]), (.pantothenicAcid, ["pantothen"]),
    ]

    public static func parse(_ lines: [String]) -> Result {
        var profile = NutrientProfile()
        let cleaned = lines.map(repair)
        let all = cleaned.joined(separator: " ").lowercased()
        let isLiquid = all.range(of: "100\\s*ml", options: .regularExpression) != nil && all.range(of: "100\\s*g\\b", options: .regularExpression) == nil
        for (i, line) in cleaned.enumerated() {
            let folded = line.searchFolded + " "
            if profile[.kcal] == nil, let kcal = energy(in: line, next: cleaned.indices.contains(i + 1) ? cleaned[i + 1] : "") { profile[.kcal] = kcal }
            guard let (nutrient, _) = rows.first(where: { row in row.1.contains { folded.contains($0) } }), profile[nutrient] == nil else { continue }
            let rest = remainder(of: line)
            // Steht der Wert in einer eigenen Zeile, folgt er meist direkt darunter.
            let value = firstAmount(in: rest) ?? (cleaned.indices.contains(i + 1) && !containsLabel(cleaned[i + 1]) ? firstAmount(in: cleaned[i + 1]) : nil)
            guard let value, let converted = convert(value, to: nutrient) else { continue }
            profile[nutrient] = converted
        }
        var review = false
        if let kcal = profile[.kcal], profile[.fat] != nil, profile[.carbs] != nil, profile[.protein] != nil {
            review = abs(profile.energyFromMacros - kcal) > max(30, kcal * 0.2)
        }
        if let sat = profile[.satFat], let fat = profile[.fat], sat > fat { review = true }
        if let sugar = profile[.sugar], let carbs = profile[.carbs], sugar > carbs { review = true }
        return Result(profile: profile, isLiquid: isLiquid, needsReview: review)
    }

    private static func containsLabel(_ line: String) -> Bool {
        let folded = line.searchFolded + " "
        return rows.contains { $0.1.contains { folded.contains($0) } }
    }

    /// Typische Lesefehler: O statt 0, l statt 1, Leerzeichen um das Komma.
    private static func repair(_ line: String) -> String {
        var text = line.replacingOccurrences(of: "(?<=[0-9][,.])[Oo]", with: "0", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\b[Oo](?=[,.][0-9])", with: "0", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\b[lI](?=[,.][0-9])", with: "1", options: .regularExpression)
        text = text.replacingOccurrences(of: "(?<=[0-9])\\s*([,.])\\s*(?=[0-9])", with: "$1", options: .regularExpression)
        return text
    }

    /// Text hinter der Bezeichnung, damit Zahlen im Namen (B12, Omega-3) nicht zählen.
    private static func remainder(of line: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "(?i)(b12|b6|b1|b2|omega-?3)") else { return line }
        return regex.stringByReplacingMatches(in: line, range: NSRange(line.startIndex..., in: line), withTemplate: "")
    }

    private static func firstAmount(in text: String) -> (Double, String)? {
        guard let regex = try? NSRegularExpression(pattern: "(?i)(<\\s*)?([0-9]{1,4}(?:[.,][0-9]{1,2})?)\\s*(mg|µg|μg|ug|mcg|g|9)?(?![0-9%])") else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        for match in regex.matches(in: text, range: range) {
            guard let r = Range(match.range(at: 2), in: text), var value = Double(text[r].replacingOccurrences(of: ",", with: ".")) else { continue }
            var unit = Range(match.range(at: 3), in: text).map { text[$0].lowercased() } ?? "g"
            // „7,09“ ist meist ein falsch gelesenes „7,0 g“.
            if unit == "9" { unit = "g" }
            let digits = String(text[r])
            if Range(match.range(at: 3), in: text) == nil, digits.count >= 4, digits.hasSuffix("9"), digits.contains(where: { ",.".contains($0) }), let trimmed = Double(digits.dropLast().replacingOccurrences(of: ",", with: ".")) { value = trimmed }
            return (value, unit)
        }
        return nil
    }

    private static func convert(_ amount: (Double, String), to nutrient: Nutrient) -> Double? {
        let (value, unit) = amount
        let grams: Double = switch unit {
        case "mg": value / 1000
        case "µg", "μg", "ug", "mcg": value / 1_000_000
        default: value
        }
        switch nutrient.unit {
        case .gram, .kcal: return grams <= 100.5 ? grams : nil
        case .milligram: return unit == "g" && value > 5 ? nil : grams * 1000
        case .microgram: return unit == "g" ? nil : grams * 1_000_000
        }
    }

    private static func energy(in line: String, next: String) -> Double? {
        let folded = line.lowercased()
        guard folded.contains("kcal") || folded.contains("kj") || line.searchFolded.contains("brennwert") || line.searchFolded.contains("energie") || line.searchFolded.contains("energy") else { return nil }
        func find(_ pattern: String, _ text: String) -> Double? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive), let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let r = Range(match.range(at: 1), in: text) else { return nil }
            return Double(text[r].replacingOccurrences(of: ",", with: "."))
        }
        for text in [line, line + " " + next] {
            if let kcal = find("([0-9]{1,4}(?:[.,][0-9])?)\\s*kcal", text), kcal <= 905 { return kcal }
            if let kcal = find("kcal\\s*[:/]?\\s*([0-9]{1,3})\\b", text), kcal <= 905 { return kcal }
            // „1520 / 362“ unter der Überschrift „kJ/kcal“
            if text.lowercased().contains("kj"), let kcal = find("[0-9]{2,4}\\s*/\\s*([0-9]{1,3})\\b", text), kcal <= 905 { return kcal }
            if let kj = find("([0-9]{2,4})\\s*kj", text), kj <= 3800 { return (kj / 4.184).rounded() }
        }
        return nil
    }
}
