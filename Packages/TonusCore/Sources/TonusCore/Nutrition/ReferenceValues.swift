import Foundation

public struct ReferenceValue: Equatable, Sendable {
    public enum Kind: Sendable {
        /// Empfohlene Zufuhr oder Schätzwert.
        case recommended
        /// Angemessene Spanne.
        case range
        /// Sollte im Schnitt nicht überschritten werden.
        case upperGuide
    }

    public let kind: Kind
    public let low: Double
    public let high: Double?
}

/// DGE/ÖGE-Referenzwerte nach Alter und Geschlecht. Sie gelten für Gruppen gesunder Menschen und sind
/// Orientierung, kein persönlicher Bedarf.
public struct ReferenceValues: Sendable {
    private struct File: Decodable {
        enum Entry: Decodable {
            case single(Double), range(Double, Double)
            init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()
                if let value = try? container.decode(Double.self) { self = .single(value) } else {
                    let pair = try container.decode([Double].self)
                    self = .range(pair[0], pair[1])
                }
            }
        }

        let source: String
        let url: String
        let groups: [String: [String: [String: Entry]]]
        let energy: [String: [String: [Double]]]
    }

    private let file: File
    public var source: String { file.source }
    public var url: String { file.url }

    public static func bundled() throws -> ReferenceValues {
        guard let url = Bundle.module.url(forResource: "reference_values", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return ReferenceValues(file: try JSONDecoder().decode(File.self, from: Data(contentsOf: url)))
    }

    static func group(for age: Int?) -> String {
        switch age ?? 30 {
        case ..<13: "10-12"
        case 13 ... 14: "13-14"
        case 15 ... 18: "15-18"
        case 19 ... 24: "19-24"
        case 25 ... 50: "25-50"
        case 51 ... 64: "51-64"
        default: "65+"
        }
    }

    private func entry(_ key: String, _ profile: UserProfile) -> (Double, Double?)? {
        guard let group = file.groups[Self.group(for: profile.ageYears)] else { return nil }
        func value(_ sex: String) -> (Double, Double?)? {
            switch group[sex]?[key] {
            case let .single(v): (v, nil)
            case let .range(a, b): (a, b)
            case nil: nil
            }
        }
        switch profile.nutrientReference {
        case .male: return value("m")
        case .female: return value("w")
        // Ohne Angabe gilt der höhere Wert, damit niemand zu niedrig orientiert wird.
        case .neutral:
            guard let m = value("m"), let w = value("w") else { return value("m") ?? value("w") }
            return m.0 >= w.0 ? m : w
        }
    }

    /// Referenz für die Tageszufuhr, sofern es eine gibt. Für Energie bewusst keine.
    public func value(for nutrient: Nutrient, profile: UserProfile) -> ReferenceValue? {
        switch nutrient {
        case .kcal: return nil
        case .protein:
            guard let perKg = entry("proteinPerKg", profile)?.0, let perDay = entry("proteinPerDay", profile)?.0 else { return nil }
            let weights = Self.proteinWeights(profile)
            let low = weights.map { perKg * $0.low } ?? perDay
            // Die Spanne nach oben gilt für Erwachsene mit regelmäßigem Krafttraining.
            return ReferenceValue(kind: .recommended, low: low.rounded(), high: profile.isMinor ? nil : (1.6 * (weights?.high ?? perDay / perKg)).rounded())
        case .fiber: return ReferenceValue(kind: .recommended, low: entry("fiber", profile)?.0 ?? 25, high: nil)
        case .salt: return ReferenceValue(kind: .upperGuide, low: 6, high: nil)
        case .water, .alcohol: return nil
        default:
            guard let (low, high) = entry(nutrient.rawValue, profile) else { return nil }
            return ReferenceValue(kind: high == nil ? .recommended : .range, low: low, high: high)
        }
    }

    /// Gewicht, auf das sich die Eiweißwerte beziehen. Die DGE rechnet bei Erwachsenen außerhalb des Normalgewichts mit dem
    /// Gewicht, das bei dieser Größe einem BMI von 22 entspricht. Die Spanne nach oben endet bei der Grenze des Normalgewichts.
    private static func proteinWeights(_ profile: UserProfile) -> (low: Double, high: Double)? {
        let weight = profile.weightKg.flatMap { $0 > 0 ? $0 : nil }
        guard !profile.isMinor, let height = profile.heightMeters else { return weight.map { ($0, $0) } }
        let usual = 22 * height * height
        guard let weight else { return (usual, usual) }
        let bmi = weight / (height * height)
        return (18.5 ... 25).contains(bmi) ? (weight, weight) : (usual, bmi > 25 ? 25 * height * height : usual)
    }

    /// Trinkmenge aus Getränken in ml.
    public func drinks(for profile: UserProfile) -> Double { entry("waterDrinks", profile)?.0 ?? 1500 }

    /// Übliche Spanne der Energiezufuhr dieser Altersgruppe (kaum aktiv bis aktiv). Nur zur Einordnung.
    public func energySpan(for profile: UserProfile) -> ClosedRange<Double>? {
        guard let group = file.energy[Self.group(for: profile.ageYears)], let m = group["m"], let w = group["w"], m.count == 3, w.count == 3 else { return nil }
        switch profile.nutrientReference {
        case .male: return m[0] ... m[2]
        case .female: return w[0] ... w[2]
        case .neutral: return w[0] ... m[2]
        }
    }
}
