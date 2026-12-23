import Foundation

/// Auswertung eines Tages.
public struct NutritionDay: Sendable {
    public let day: DayKey
    public let total: NutrientProfile
    public let byMeal: [String: NutrientProfile]
    public let entryCount: Int
    public let mealCount: Int
    /// Trinkmenge in ml aus Wasser und Getränken.
    public let drinks: Double
    /// Anteil der Energie, für den ein Nährstoffwert bekannt ist (0 bis 1).
    private let known: [Nutrient: Double]
    /// Spanne der Energie, wenn geschätzte Mengen dabei sind.
    public let energyRange: ClosedRange<Double>?

    public init(day: DayKey, entries: [DiaryEntry], water: [WaterEntry] = []) {
        self.day = day
        var total = NutrientProfile()
        var byMeal: [String: NutrientProfile] = [:]
        var weight: [Nutrient: Double] = [:]
        var sum = 0.0, low = 0.0, high = 0.0, drinks = water.reduce(0) { $0 + $1.milliliters }
        for entry in entries {
            let values = entry.nutrients
            total = total + values
            byMeal[entry.mealID] = (byMeal[entry.mealID] ?? NutrientProfile()) + values
            // Auch energiefreie Einträge zählen etwas, damit Wasser die Abdeckung nicht verfälscht.
            let share = max(values.amount(.kcal), 1)
            sum += share
            for nutrient in values.values.keys { weight[nutrient, default: 0] += share }
            let kcal = values.amount(.kcal)
            low += kcal * (entry.amountLow ?? entry.amount) / max(entry.amount, 0.001)
            high += kcal * (entry.amountHigh ?? entry.amount) / max(entry.amount, 0.001)
            if entry.food.countsAsDrink { drinks += entry.amount }
        }
        self.total = total
        self.byMeal = byMeal
        entryCount = entries.count
        mealCount = Set(entries.map(\.mealID)).count
        self.drinks = drinks
        known = weight.mapValues { sum > 0 ? $0 / sum : 0 }
        energyRange = high - low > 1 ? low ... high : nil
    }

    public func coverage(of nutrient: Nutrient) -> Double { known[nutrient] ?? 0 }

    /// Genug eingetragen, um den Tag in Durchschnitte aufzunehmen.
    public var looksComplete: Bool { entryCount >= 4 && mealCount >= 2 }
}

public struct NutrientInsight: Identifiable, Sendable {
    public let nutrient: Nutrient
    public let average: Double
    public let reference: ReferenceValue
    public var id: String { nutrient.rawValue }
    public var share: Double { average / max(reference.low, 0.0001) }
}

/// Durchschnitt mehrerer Tage und behutsame Hinweise.
public struct NutritionReview: Sendable {
    public let days: [NutritionDay]
    public let averages: NutrientProfile
    /// Nährstoffe, die im Schnitt deutlich unter der Referenz liegen, die auffälligsten zuerst.
    public let low: [NutrientInsight]
    public let notes: [String]

    /// Nährstoffe, die sich über übliche Lebensmittel gut beeinflussen lassen. Vitamin D bildet vor allem die Haut.
    private static let watched: [Nutrient] = [.fiber, .protein, .calcium, .magnesium, .iron, .zinc, .iodine, .potassium, .folate, .vitC, .vitB1, .vitB2, .vitB12, .vitA, .vitE]

    public init(days: [NutritionDay], profile: UserProfile, references: ReferenceValues) {
        let complete = days.filter(\.looksComplete)
        self.days = complete
        var averages = NutrientProfile()
        for nutrient in Nutrient.allCases {
            let usable = complete.filter { $0.coverage(of: nutrient) >= 0.6 }
            if let mean = usable.map({ $0.total.amount(nutrient) }).mean { averages[nutrient] = mean }
        }
        self.averages = averages
        var low: [NutrientInsight] = []
        if complete.count >= 3 {
            for nutrient in Self.watched {
                guard complete.filter({ $0.coverage(of: nutrient) >= 0.7 }).count >= 3, let average = averages[nutrient], let reference = references.value(for: nutrient, profile: profile) else { continue }
                let insight = NutrientInsight(nutrient: nutrient, average: average, reference: reference)
                if insight.share < 0.75 { low.append(insight) }
            }
        }
        self.low = low.sorted { $0.share < $1.share }

        var notes: [String] = []
        if complete.count >= 3, let kcal = averages[.kcal], let span = references.energySpan(for: profile), kcal < span.lowerBound * 0.7 {
            // Bewusst ohne Zahl und ohne Ziel: Es geht um ausreichendes Essen, nicht ums Zählen.
            notes.append(profile.isMinor
                ? L("Deine Einträge sind für dein Alter eher wenig. Falls nichts fehlt: Dein Körper wächst und trainiert, dafür braucht er regelmäßige, satt machende Mahlzeiten. Sprich gern mit jemandem darüber, dem du vertraust.")
                : L("Deine Einträge sind eher wenig. Falls nichts fehlt: Für Training und Erholung braucht dein Körper regelmäßige, satt machende Mahlzeiten."))
        }
        let drinks = complete.map(\.drinks).mean ?? 0
        if complete.count >= 3, drinks > 0, drinks < references.drinks(for: profile) * 0.6 { notes.append(L("Du trinkst laut Tagebuch recht wenig. Ein Glas zu jeder Mahlzeit und eines beim Training helfen.")) }
        self.notes = notes
    }
}

/// Übersetzt erkannte Bildinhalte in Lebensmittel samt geschätzter Menge.
public struct PhotoFoodMapper: Sendable {
    public struct Match: Identifiable, Hashable, Sendable {
        public let label: String
        public let code: String
        public let confidence: Double
        /// Typische Menge und plausible Spanne in Gramm.
        public let grams: Double
        public let low: Double
        public let high: Double
        public var id: String { code }
    }

    struct Rule: Decodable, Sendable {
        let code: String
        let grams: Double
        /// 2 = konkretes Lebensmittel, 1 = Sammelbegriff.
        let detail: Int
    }

    let rules: [String: Rule]

    public static func bundled() throws -> PhotoFoodMapper {
        guard let url = Bundle.module.url(forResource: "photo_labels", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return PhotoFoodMapper(rules: try JSONDecoder().decode([String: Rule].self, from: Data(contentsOf: url)))
    }

    public var labels: Set<String> { Set(rules.keys) }

    /// Ein Bildausschnitt mit den vom System erkannten Begriffen. `area` ist sein Anteil am Bild.
    public struct Region: Sendable {
        public let area: Double
        public let labels: [(label: String, confidence: Double)]
        public init(area: Double, labels: [(label: String, confidence: Double)]) { self.area = area; self.labels = labels }
    }

    /// Fasst Gesamtbild und Ausschnitte zusammen. Sammelbegriffe entfallen, sobald etwas Konkretes erkannt wurde.
    public func matches(in regions: [Region], limit: Int = 6) -> [Match] {
        var best: [String: (rule: Rule, label: String, confidence: Double, area: Double, hits: Int)] = [:]
        for region in regions {
            for (label, confidence) in region.labels where confidence >= 0.12 {
                guard let rule = rules[label] else { continue }
                if let old = best[rule.code] {
                    let stronger = confidence > old.confidence
                    best[rule.code] = (stronger ? rule : old.rule, stronger ? label : old.label, max(confidence, old.confidence), max(old.area, region.area), old.hits + 1)
                } else {
                    best[rule.code] = (rule, label, confidence, region.area, 1)
                }
            }
        }
        var list = best.values.map { value -> (Match, Int) in
            // Mehrfach erkannt erhöht die Sicherheit leicht.
            let confidence = min(0.98, value.confidence + Double(value.hits - 1) * 0.04)
            // Unsicherheit der Menge: ohne Tiefenmessung mindestens ein Drittel nach oben und unten.
            let spread = 0.35 + (1 - confidence) * 0.25
            let match = Match(label: value.label, code: value.rule.code, confidence: confidence, grams: value.rule.grams, low: (value.rule.grams * (1 - spread)).rounded(toStep: 5), high: (value.rule.grams * (1 + spread)).rounded(toStep: 5))
            return (match, value.rule.detail)
        }
        if list.contains(where: { $0.1 >= 2 && $0.0.confidence >= 0.3 }) { list.removeAll { $0.1 < 2 } }
        return list.map(\.0).sorted { ($1.confidence, $0.code) < ($0.confidence, $1.code) }.prefix(limit).map { $0 }
    }
}
