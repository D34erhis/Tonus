import Foundation

public enum NutrientUnit: String, Sendable {
    case kcal, gram = "g", milligram = "mg", microgram = "µg"
}

public enum NutrientSection: String, CaseIterable, Sendable, Identifiable {
    case energy, macros, carbs, fats, vitamins, minerals, more

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .energy: L("Energie")
        case .macros: L("Hauptnährstoffe")
        case .carbs: L("Kohlenhydrate im Detail")
        case .fats: L("Fette im Detail")
        case .vitamins: L("Vitamine")
        case .minerals: L("Mineralstoffe und Spurenelemente")
        case .more: L("Weitere Werte")
        }
    }

    public var nutrients: [Nutrient] { Nutrient.allCases.filter { $0.section == self } }
}

/// Alle erfassten Nährstoffe. Die Rohwerte entsprechen den Spalten der Lebensmitteldatenbank.
public enum Nutrient: String, CaseIterable, Codable, Sendable, Identifiable, CodingKeyRepresentable {
    case kcal
    case protein, carbs, fat, fiber, salt, water, alcohol
    case sugar, starch, glucose, fructose, sucrose, lactose, polyols
    case satFat, monoFat, polyFat, omega3, omega6, epa, dha, cholesterol
    case vitA, vitB1, vitB2, niacin, pantothenicAcid, vitB6, biotin, folate, vitB12, vitC, vitD, vitE, vitK
    case calcium, magnesium, potassium, sodium, chloride, phosphorus, iron, zinc, iodine, copper, manganese, fluoride, chromium, molybdenum, sulfur
    case essentialAminoAcids, leucine

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .kcal: L("Energie")
        case .protein: L("Eiweiß")
        case .carbs: L("Kohlenhydrate")
        case .fat: L("Fett")
        case .fiber: L("Ballaststoffe")
        case .salt: L("Salz")
        case .water: L("Wasser im Essen")
        case .alcohol: L("Alkohol")
        case .sugar: L("Zucker")
        case .starch: L("Stärke")
        case .glucose: L("Traubenzucker")
        case .fructose: L("Fruchtzucker")
        case .sucrose: L("Haushaltszucker")
        case .lactose: L("Milchzucker")
        case .polyols: L("Zuckeralkohole")
        case .satFat: L("Gesättigte Fettsäuren")
        case .monoFat: L("Einfach ungesättigte Fettsäuren")
        case .polyFat: L("Mehrfach ungesättigte Fettsäuren")
        case .omega3: L("Omega-3-Fettsäuren")
        case .omega6: L("Omega-6-Fettsäuren")
        case .epa: L("EPA")
        case .dha: L("DHA")
        case .cholesterol: L("Cholesterin")
        case .vitA: L("Vitamin A")
        case .vitB1: L("Vitamin B1")
        case .vitB2: L("Vitamin B2")
        case .niacin: L("Niacin (B3)")
        case .pantothenicAcid: L("Pantothensäure (B5)")
        case .vitB6: L("Vitamin B6")
        case .biotin: L("Biotin (B7)")
        case .folate: L("Folat (B9)")
        case .vitB12: L("Vitamin B12")
        case .vitC: L("Vitamin C")
        case .vitD: L("Vitamin D")
        case .vitE: L("Vitamin E")
        case .vitK: L("Vitamin K")
        case .calcium: L("Calcium")
        case .magnesium: L("Magnesium")
        case .potassium: L("Kalium")
        case .sodium: L("Natrium")
        case .chloride: L("Chlorid")
        case .phosphorus: L("Phosphor")
        case .iron: L("Eisen")
        case .zinc: L("Zink")
        case .iodine: L("Jod")
        case .copper: L("Kupfer")
        case .manganese: L("Mangan")
        case .fluoride: L("Fluorid")
        case .chromium: L("Chrom")
        case .molybdenum: L("Molybdän")
        case .sulfur: L("Schwefel")
        case .essentialAminoAcids: L("Essenzielle Aminosäuren")
        case .leucine: L("Leucin")
        }
    }

    public var unit: NutrientUnit {
        switch self {
        case .kcal: .kcal
        case .vitA, .vitD, .vitK, .biotin, .folate, .vitB12, .iodine, .fluoride, .chromium, .molybdenum: .microgram
        case .cholesterol, .vitB1, .vitB2, .niacin, .pantothenicAcid, .vitB6, .vitC, .vitE, .calcium, .magnesium, .potassium, .sodium,
             .chloride, .phosphorus, .iron, .zinc, .copper, .manganese, .sulfur: .milligram
        default: .gram
        }
    }

    public var section: NutrientSection {
        switch self {
        case .kcal: .energy
        case .protein, .carbs, .fat, .fiber, .salt: .macros
        case .sugar, .starch, .glucose, .fructose, .sucrose, .lactose, .polyols: .carbs
        case .satFat, .monoFat, .polyFat, .omega3, .omega6, .epa, .dha, .cholesterol: .fats
        case .vitA, .vitB1, .vitB2, .niacin, .pantothenicAcid, .vitB6, .biotin, .folate, .vitB12, .vitC, .vitD, .vitE, .vitK: .vitamins
        case .calcium, .magnesium, .potassium, .sodium, .chloride, .phosphorus, .iron, .zinc, .iodine, .copper, .manganese, .fluoride,
             .chromium, .molybdenum, .sulfur: .minerals
        case .water, .alcohol, .essentialAminoAcids, .leucine: .more
        }
    }

    /// Passende Genauigkeit: 12,4 g · 0,85 mg · 340 mg
    public func format(_ value: Double) -> String {
        if self == .kcal { return Fmt.number(value, digits: 0) + " kcal" }
        let digits = value >= 100 ? 0 : (value >= 10 ? 1 : (value >= 1 ? 1 : 2))
        return Fmt.number(value, digits: digits) + " " + unit.rawValue
    }
}

/// Nährwerte, je 100 g oder für eine Menge. Fehlende Angaben bleiben fehlend und zählen nicht als null.
public struct NutrientProfile: Codable, Equatable, Hashable, Sendable {
    public private(set) var values: [Nutrient: Double]

    public init(_ values: [Nutrient: Double] = [:]) { self.values = values.filter { $0.value.isFinite } }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode([String: Double].self)
        values = Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in Nutrient(rawValue: key).map { ($0, value) } })
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        let rounded = values.map { ($0.key.rawValue, ($0.value * 10_000).rounded() / 10_000) }
        try container.encode(Dictionary(uniqueKeysWithValues: rounded))
    }

    public subscript(_ nutrient: Nutrient) -> Double? {
        get { values[nutrient] }
        set { values[nutrient] = newValue }
    }

    /// Wert oder 0, wenn keine Angabe vorliegt.
    public func amount(_ nutrient: Nutrient) -> Double { values[nutrient] ?? 0 }

    public func scaled(by factor: Double) -> NutrientProfile { NutrientProfile(values.mapValues { $0 * factor }) }

    public static func + (a: NutrientProfile, b: NutrientProfile) -> NutrientProfile {
        NutrientProfile(a.values.merging(b.values, uniquingKeysWith: +))
    }

    /// Energie aus den Hauptnährstoffen nach den EU-Faktoren (LMIV, Anhang XIV).
    public var energyFromMacros: Double {
        amount(.fat) * 9 + amount(.carbs) * 4 + amount(.protein) * 4 + amount(.fiber) * 2 + amount(.alcohol) * 7 - amount(.polyols) * 1.6
    }

    /// Anteile von Eiweiß, Kohlenhydraten und Fett an der Energie (zusammen 1).
    public var macroShares: (protein: Double, carbs: Double, fat: Double)? {
        let p = amount(.protein) * 4, c = amount(.carbs) * 4, f = amount(.fat) * 9
        let sum = p + c + f
        return sum > 0 ? (p / sum, c / sum, f / sum) : nil
    }
}
