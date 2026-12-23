import Foundation

/// Übersetzt erkannte Bildinhalte in Lebensmittel samt geschätzter Menge.
///
/// Die Bilderkennung nennt zu einem Burger auch Fleisch, Käse, Salat und Brot. Damit daraus nicht fünf Einträge werden,
/// kennt die Tabelle Ober- und Unterbegriffe, Bestandteile von Gerichten und Dinge, die sich zum Verwechseln ähnlich sehen.
public struct PhotoFoodMapper: Sendable {
    public struct Match: Identifiable, Hashable, Sendable {
        public let label: String
        public let code: String
        /// Schlüssel anderer Sorten oder Zubereitungen, die auf dem Foto genauso aussehen können.
        public let others: [String]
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
        /// 2 = konkretes Lebensmittel, 1 = Sammelbegriff, 0 = meist nur Beilage zum Garnieren.
        let detail: Int
        var others: [String]?
    }

    /// Zwei Begriffe zusammen ergeben ein genaueres Gericht, etwa Burger und Käse.
    struct Pair: Decodable, Sendable {
        let dish: String
        let with: [String]
        let rule: Rule
    }

    struct Table: Decodable, Sendable {
        var labels: [String: Rule]
        /// Unterbegriff: Oberbegriff.
        var broader: [String: String] = [:]
        /// Oberbegriffe, die bei mehreren Unterbegriffen zugleich für die Mischung stehen.
        var mixtures: Set<String> = []
        /// Gericht: Zutaten, die darin zu sehen sind.
        var parts: [String: Set<String>] = [:]
        var alike: [Set<String>] = []
        var pairs: [Pair] = []
    }

    /// Ein Bildausschnitt mit den vom System erkannten Begriffen. `area` ist sein Anteil am Bild.
    public struct Region: Sendable {
        public let area: Double
        public let labels: [(label: String, confidence: Double)]
        public init(area: Double, labels: [(label: String, confidence: Double)]) { self.area = area; self.labels = labels }
    }

    let table: Table

    init(table: Table) { self.table = table }

    public static func bundled() throws -> PhotoFoodMapper {
        guard let url = Bundle.module.url(forResource: "photo_labels", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return PhotoFoodMapper(table: try JSONDecoder().decode(Table.self, from: Data(contentsOf: url)))
    }

    public var labels: Set<String> { Set(table.labels.keys) }

    /// Darunter gilt ein Begriff als nicht gesehen.
    private static let minimum = 0.12
    /// Darunter entfällt ein Vorschlag, sobald etwas Sichereres dabei ist.
    private static let doubtful = 0.25

    /// Fasst Gesamtbild und Ausschnitte zusammen, die sichersten Vorschläge zuerst.
    public func matches(in regions: [Region], limit: Int = 6) -> [Match] {
        var seen: [String: (confidence: Double, hits: Int)] = [:]
        for region in regions {
            for (label, confidence) in resolved(region) {
                let old = seen[label]
                seen[label] = (max(confidence, old?.confidence ?? 0), (old?.hits ?? 0) + 1)
            }
        }
        // Mehrfach erkannt erhöht die Sicherheit leicht.
        var found = seen.mapValues { min(0.98, $0.confidence + Double(min($0.hits - 1, 3)) * 0.03) }
        let precise = preciseRules(for: &found)
        for (label, confidence) in found {
            if let parent = table.broader[label], table.mixtures.contains(parent), let whole = found[parent], whole >= confidence { found[label] = nil }
        }
        removeParts(from: &found)
        for group in table.alike {
            let present = found.filter { group.contains($0.key) }
            guard present.count > 1, let best = present.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) else { continue }
            for label in present.keys where label != best.key { found[label] = nil }
        }

        var best: [String: (rule: Rule, label: String, confidence: Double)] = [:]
        for (label, confidence) in found {
            guard let rule = precise[label] ?? table.labels[label] else { continue }
            if let old = best[rule.code], (old.confidence, label) > (confidence, old.label) { continue }
            best[rule.code] = (rule, label, confidence)
        }
        var list = Array(best.values)
        // Die Zitronenscheibe am Tellerrand soll nie vor dem eigentlichen Essen stehen.
        if list.contains(where: { $0.rule.detail > 0 }) { list.removeAll { $0.rule.detail == 0 } }
        if list.contains(where: { $0.rule.detail >= 2 && $0.confidence >= 0.3 }) { list.removeAll { $0.rule.detail < 2 } }
        if list.contains(where: { $0.confidence >= 0.4 }) { list.removeAll { $0.confidence < Self.doubtful } }
        return list.sorted { ($1.confidence, $0.rule.code) < ($0.confidence, $1.rule.code) }.prefix(limit).map(match)
    }

    private func match(_ item: (rule: Rule, label: String, confidence: Double)) -> Match {
        // Unsicherheit der Menge: ohne Tiefenmessung mindestens ein Drittel nach oben und unten.
        let spread = 0.35 + (1 - item.confidence) * 0.25, grams = item.rule.grams
        return Match(label: item.label, code: item.rule.code, others: item.rule.others ?? [], confidence: item.confidence, grams: grams, low: (grams * (1 - spread)).rounded(toStep: 5), high: (grams * (1 + spread)).rounded(toStep: 5))
    }

    /// Entscheidet je Ausschnitt zwischen Ober- und Unterbegriff. Ein Oberbegriff ist immer mindestens so sicher
    /// wie sein Unterbegriff und sagt deshalb nur dann etwas Eigenes, wenn er deutlich sicherer ist.
    private func resolved(_ region: Region) -> [String: Double] {
        var labels = Dictionary(region.labels.filter { $0.confidence >= Self.minimum && table.labels[$0.label] != nil }.map { ($0.label, $0.confidence) }, uniquingKeysWith: max)
        for parent in table.mixtures {
            guard labels[parent] != nil else { continue }
            let children = labels.filter { table.broader[$0.key] == parent }
            let strong = children.filter { $0.value >= (children.values.max() ?? 0) * 0.5 }
            if strong.count > 1 { for child in children.keys { labels[child] = nil } }
        }
        for (child, confidence) in labels.sorted(by: { (depth($0.key), $0.key) > (depth($1.key), $1.key) }) where labels[child] != nil {
            var next = table.broader[child]
            while let parent = next {
                if let whole = labels[parent] {
                    if confidence >= whole * 0.5 { labels[parent] = nil } else if (table.labels[parent]?.detail ?? 0) >= 2 { labels[child] = nil; break }
                }
                next = table.broader[parent]
            }
        }
        return labels
    }

    private func depth(_ label: String) -> Int {
        var depth = 0, next = table.broader[label]
        while let parent = next { depth += 1; next = table.broader[parent] }
        return depth
    }

    /// Streicht Zutaten, sobald das Gericht selbst erkannt ist.
    private func removeParts(from found: inout [String: Double]) {
        for (dish, parts) in table.parts.sorted(by: { $0.key < $1.key }) {
            guard let whole = found[dish] else { continue }
            let present = found.filter { parts.contains($0.key) }
            guard whole >= 0.5 || (whole >= 0.3 && present.count > 1) else { continue }
            for (part, confidence) in present where whole >= confidence * 0.35 { found[part] = nil }
        }
    }

    /// Genauere Gerichte aus zwei Begriffen. Der zweite steckt dann im Gericht und zählt nicht mehr für sich.
    private func preciseRules(for found: inout [String: Double]) -> [String: Rule] {
        var rules: [String: Rule] = [:]
        for pair in table.pairs where rules[pair.dish] == nil {
            guard let dish = found[pair.dish], dish >= 0.3, pair.with.contains(where: { (found[$0] ?? 0) >= 0.3 }) else { continue }
            rules[pair.dish] = pair.rule
            for label in pair.with { found[label] = nil }
        }
        return rules
    }
}
