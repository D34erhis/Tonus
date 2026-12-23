import Foundation

public struct FoodSearchResult: Sendable {
    public var own: [FoodItem] = []
    public var generic: [FoodItem] = []
    public var products: [FoodItem] = []

    public init() {}
    public var isEmpty: Bool { own.isEmpty && generic.isEmpty && products.isEmpty }
}

/// Offline-Lebensmittel: nationale Nährstoffdatenbank (BLS) und Barcode-Produkte (Open Food Facts).
public final class FoodCatalog: @unchecked Sendable {
    struct Entry {
        let id: Int
        let name: String
        let folded: String
        let words: [String]
        let aliases: [String]
        let official: String
        let rank: Int
    }

    private let foods: SQLiteDatabase
    private let products: SQLiteDatabase
    private let nutrients: [Nutrient?]
    private let categories: [FoodCategory]
    let entries: [Entry]

    public init(foodsPath: String, productsPath: String) throws {
        foods = try SQLiteDatabase(path: foodsPath, readOnly: true)
        products = try SQLiteDatabase(path: productsPath, readOnly: true)
        var meta: [String: String] = [:]
        try foods.query("SELECT key, value FROM meta") { meta[$0.text(0)] = $0.text(1) }
        nutrients = (meta["nutrients"] ?? "").split(separator: ",").map { Nutrient(rawValue: String($0)) }
        categories = (meta["categories"] ?? "").split(separator: ",").map { FoodCategory(rawValue: String($0)) ?? .sonstiges }
        var list: [Entry] = []
        list.reserveCapacity(7200)
        try foods.query("SELECT id, name, aka, official, rank FROM food") { row in
            let name = row.text(1)
            let folded = name.searchFolded
            let aka = row.text(2)
            list.append(Entry(id: row.int(0), name: name, folded: folded, words: folded.split(separator: " ").map(String.init),
                              aliases: aka.isEmpty ? [] : aka.split(separator: "|").map { String($0).searchFolded },
                              official: row.text(3) == name ? "" : row.text(3).searchFolded, rank: row.int(4)))
        }
        entries = list
    }

    // MARK: Einzelabrufe

    private static let foodColumns = "id, code, name, official, cat, liquid, portions, nutrients"

    private func food(_ row: SQLiteDatabase.Row) -> FoodItem {
        let bytes = row.data(7)
        var values: [Nutrient: Double] = [:]
        for (i, nutrient) in nutrients.enumerated() {
            guard let nutrient, (i + 1) * 4 <= bytes.count else { continue }
            let bits = bytes.subdata(in: i * 4 ..< i * 4 + 4).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
            let value = Float(bitPattern: UInt32(littleEndian: bits))
            if value.isFinite { values[nutrient] = Double(value) }
        }
        let portions = ((try? JSONSerialization.jsonObject(with: Data(row.text(6).utf8))) as? [[Any]] ?? []).compactMap { pair -> Portion? in
            guard pair.count == 2, let label = pair[0] as? String, let grams = (pair[1] as? NSNumber)?.doubleValue else { return nil }
            return Portion(label, grams)
        }
        let name = row.text(2), official = row.text(3)
        return FoodItem(ref: .generic(code: row.text(1), id: row.int(0)), name: name, detail: Self.detail(official, for: name),
                        category: categories.indices.contains(row.int(4)) ? categories[row.int(4)] : .sonstiges, isLiquid: row.int(5) == 1,
                        per100: NutrientProfile(values), portions: portions, quality: .reference)
    }

    /// Amtlicher Name, sofern er mehr sagt als der kurze: „Banane roh“ sagt zu „Banane“ nichts Neues.
    static func detail(_ official: String, for name: String) -> String? {
        let known = name.searchFolded.filter { $0 != " " }
        let isRedundant = official.searchFolded.split(separator: " ").allSatisfy { known.contains($0) || $0 == "roh" || $0 == "frisch" }
        return isRedundant ? nil : official
    }

    public func food(id: Int) -> FoodItem? {
        var result: FoodItem?
        try? foods.query("SELECT \(Self.foodColumns) FROM food WHERE id = ?", [.int(id)]) { result = food($0) }
        return result
    }

    public func food(code: String) -> FoodItem? {
        var result: FoodItem?
        try? foods.query("SELECT \(Self.foodColumns) FROM food WHERE code = ? ORDER BY rank DESC LIMIT 1", [.text(code)]) { result = food($0) }
        return result
    }

    private static let productColumns = "p.code, p.name, p.brand, p.qty, p.cat, p.liquid, p.serving, p.kcal, p.protein, p.carbs, p.fat, p.fiber, p.sugar, p.satFat, p.salt, p.alcohol"

    private func product(_ row: SQLiteDatabase.Row) -> FoodItem {
        var values: [Nutrient: Double] = [.kcal: Double(row.int(7))]
        for (i, nutrient, scale) in [(8, Nutrient.protein, 10.0), (9, .carbs, 10), (10, .fat, 10), (11, .fiber, 10), (12, .sugar, 10), (13, .satFat, 10), (14, .salt, 100), (15, .alcohol, 10)] {
            let raw = row.int(i)
            if raw >= 0 { values[nutrient] = Double(raw) / scale }
        }
        let quantity = row.text(3)
        return FoodItem(ref: .product(barcode: Barcode.display(row.int(0))), name: row.text(1), brand: row.text(2).isEmpty ? nil : row.text(2), detail: quantity.isEmpty ? nil : quantity,
                        category: categories.indices.contains(row.int(4)) ? categories[row.int(4)] : .sonstiges, isLiquid: row.int(5) == 1, per100: NutrientProfile(values),
                        portions: ProductPortions.make(serving: Double(row.int(6)), quantity: quantity, isLiquid: row.int(5) == 1), quality: .community)
    }

    public func product(barcode: String) -> FoodItem? {
        guard let code = Barcode.normalize(barcode), let number = Int(code) else { return nil }
        var result: FoodItem?
        try? products.query("SELECT \(Self.productColumns) FROM product p WHERE p.code = ?", [.int(number)]) { result = product($0) }
        return result
    }

    public var productCount: Int {
        var n = 0
        try? products.query("SELECT COUNT(*) FROM product") { n = $0.int(0) }
        return n
    }

    // MARK: Suche

    public func search(_ text: String, own: [FoodItem] = [], limit: Int = 40) -> FoodSearchResult {
        var result = FoodSearchResult()
        let query = FoodQuery(text)
        guard !query.words.isEmpty else { return result }
        if let code = Barcode.normalize(text), let item = product(barcode: code) { result.products = [item]; return result }

        result.own = own.compactMap { item -> (FoodItem, Double)? in
            let folded = item.name.searchFolded
            let brand = (item.brand ?? "").searchFolded
            return query.score(folded: folded, words: folded.split(separator: " ").map(String.init), aliases: brand.isEmpty ? [] : [brand], official: "").map { (item, $0) }
        }.sorted { $0.1 > $1.1 }.prefix(12).map(\.0)

        var hits: [(Int, Double)] = []
        for entry in entries {
            if let score = query.score(folded: entry.folded, words: entry.words, aliases: entry.aliases, official: entry.official) {
                // Bei Nudeln, Reis usw. ist die gekochte Menge auf dem Teller gemeint.
                hits.append((entry.id, score + Double(entry.rank) * 34 + (entry.rank > 0 ? 70 : 0) + (entry.folded.hasSuffix(" gekocht") ? 6 : 0)))
            }
        }
        if hits.count < 4 {
            let known = Set(hits.map(\.0))
            for entry in entries where entry.rank > 0 && !known.contains(entry.id) {
                if let score = query.fuzzyScore(words: entry.words, aliases: entry.aliases) { hits.append((entry.id, score + Double(entry.rank) * 20)) }
            }
        }
        result.generic = hits.sorted { ($1.1, $0.0) < ($0.1, $1.0) }.prefix(limit).compactMap { food(id: $0.0) }

        // Rückgabe in Reihenfolge der Beliebtheit, danach nach Treffergüte sortiert.
        let match = query.words.map { $0 + "*" }.joined(separator: " AND ")
        var found: [(FoodItem, Double)] = []
        try? products.query("SELECT \(Self.productColumns), p.id FROM product_fts f JOIN product p ON p.id = f.rowid WHERE product_fts MATCH ? ORDER BY f.rowid LIMIT 160", [.text(match)]) { row in
            let item = product(row)
            let folded = item.name.searchFolded
            let score = query.score(folded: folded, words: folded.split(separator: " ").map(String.init), aliases: [(item.brand ?? "").searchFolded], official: "") ?? 0
            found.append((item, score - Double(found.count) * 1.6))
        }
        var seen: Set<String> = []
        result.products = found.sorted { $0.1 > $1.1 }.map(\.0).filter { item in
            seen.insert("\(item.name.searchFolded)|\((item.brand ?? "").searchFolded)|\(Int(item.per100.amount(.kcal) / 5))").inserted
        }.prefix(limit).map { $0 }
        return result
    }

    /// Andere Zubereitungen und naheliegende Varianten, etwa „Kartoffeln, gekocht“ → „Bratkartoffeln“.
    /// Die ersten vier Stellen des Schlüssels bezeichnen im BLS das Lebensmittel, der Rest die Zubereitung.
    public func variants(of food: FoodItem, limit: Int = 12) -> [FoodItem] {
        guard case let .generic(code, _) = food.ref else { return [] }
        var found: [FoodItem] = []
        if let group = code.first, !"XY".contains(group) {
            try? foods.query("SELECT \(Self.foodColumns) FROM food WHERE code LIKE ? AND rank > 0 ORDER BY rank DESC, length(name) LIMIT 6", [.text(code.prefix(4) + "%")]) { found.append(self.food($0)) }
        }
        var word = food.shortName
        if word.count > 5, word.hasSuffix("n") { word.removeLast() }
        if word.count > 2 {
            try? foods.query("SELECT \(Self.foodColumns) FROM food WHERE name LIKE ? AND rank >= 3 ORDER BY rank DESC, length(name) LIMIT 20", [.text("%\(word)%")]) { found.append(self.food($0)) }
        }
        var seen: Set<String> = [food.id]
        return Array(found.filter { seen.insert($0.id).inserted }.prefix(limit))
    }

    /// Alltagslebensmittel mit viel eines Nährstoffs je üblicher Portion.
    public func sources(of nutrient: Nutrient, limit: Int = 6, minimumRank: Int = 3) -> [FoodItem] {
        guard let index = nutrients.firstIndex(of: nutrient) else { return [] }
        var hits: [(FoodItem, Double)] = []
        try? foods.query("SELECT \(Self.foodColumns) FROM food WHERE rank >= ?", [.int(minimumRank)]) { row in
            let bytes = row.data(7)
            guard (index + 1) * 4 <= bytes.count else { return }
            let item = food(row)
            guard let value = item.per100[nutrient], value > 0, item.per100.amount(.alcohol) < 0.5, ![.gewuerze, .gerichte, .suess, .snacks, .suppen, .sossen].contains(item.category) else { return }
            hits.append((item, value * min(item.portions.first?.grams ?? 100, 250) / 100))
        }
        var groups: [FoodCategory: Int] = [:]
        var names: Set<String> = []
        return hits.sorted { $0.1 > $1.1 }.filter { item, _ in
            guard groups[item.category, default: 0] < 2, names.insert(item.shortName).inserted else { return false }
            groups[item.category, default: 0] += 1
            return true
        }.prefix(limit).map(\.0)
    }
}

// MARK: - Treffergüte

struct FoodQuery {
    let text: String
    let words: [String]

    init(_ raw: String) {
        text = raw.searchFolded
        words = text.split(separator: " ").map(String.init)
    }

    func score(folded: String, words target: [String], aliases: [String], official: String) -> Double? {
        if folded == text { return 1000 - Double(folded.count) * 0.1 }
        if aliases.contains(text) { return 900 }
        var total = 0.0
        for word in words {
            var best = 0.0
            for candidate in target {
                if candidate == word { best = 100; break }
                if candidate.hasPrefix(word) { best = max(best, 82 - Double(candidate.count - word.count)) } else if word.count >= 3, candidate.hasSuffix(word) { best = max(best, 58) } else if word.count >= 3, candidate.contains(word) { best = max(best, 42) }
            }
            if best < 80 {
                for alias in aliases {
                    if alias == word { best = max(best, 92) } else if alias.hasPrefix(word) { best = max(best, 74) } else if word.count >= 3, alias.contains(word) { best = max(best, 40) }
                }
            }
            if best < 30, word.count >= 3, !official.isEmpty, official.contains(word) { best = 30 }
            if best == 0 { return nil }
            total += best
        }
        var score = total / Double(words.count) * 4
        if folded.hasPrefix(text) { score += 170 } else if let first = target.first, first.hasPrefix(words[0]) { score += 80 }
        score -= Double(max(0, target.count - words.count)) * 9
        return score
    }

    /// Verzeiht Tippfehler, wenn es sonst kaum Treffer gibt.
    func fuzzyScore(words target: [String], aliases: [String]) -> Double? {
        let candidates = target + aliases.flatMap { $0.split(separator: " ").map(String.init) }
        var total = 0.0
        for word in words {
            let allowed = word.count >= 8 ? 2 : (word.count >= 4 ? 1 : 0)
            guard allowed > 0 else { return nil }
            var best = Int.max
            for candidate in candidates where abs(candidate.count - word.count) <= allowed || candidate.count > word.count {
                let part = candidate.count > word.count + allowed ? String(candidate.prefix(word.count)) : candidate
                best = min(best, Self.distance(word, part, limit: allowed))
            }
            guard best <= allowed else { return nil }
            total += 60 - Double(best) * 15
        }
        return total / Double(words.count) * 3
    }

    static func distance(_ a: String, _ b: String, limit: Int) -> Int {
        let a = Array(a.utf8), b = Array(b.utf8)
        if abs(a.count - b.count) > limit { return limit + 1 }
        var twoBack = [Int](repeating: 0, count: b.count + 1)
        var previous = Array(0 ... b.count)
        for i in 1 ... max(a.count, 1) where !a.isEmpty {
            var current = [i] + [Int](repeating: 0, count: b.count)
            var lowest = i
            for j in 1 ... max(b.count, 1) where !b.isEmpty {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { current[j] = min(current[j], twoBack[j - 2] + 1) }
                lowest = min(lowest, current[j])
            }
            if lowest > limit { return limit + 1 }
            twoBack = previous
            previous = current
        }
        return previous[b.count]
    }
}

// MARK: - Barcode und Packungsgrößen

public enum Barcode {
    /// Prüft EAN-8, UPC-A, EAN-13 und GTIN-14 samt Prüfziffer. Liefert die Ziffern oder nil.
    public static func normalize(_ raw: String) -> String? {
        let digits = raw.filter(\.isNumber)
        guard digits.count == raw.trimmingCharacters(in: .whitespacesAndNewlines).count, [8, 12, 13, 14].contains(digits.count) else { return nil }
        let numbers = digits.compactMap(\.wholeNumberValue)
        var sum = 0
        for (i, n) in numbers.dropLast().reversed().enumerated() { sum += n * (i % 2 == 0 ? 3 : 1) }
        return (10 - sum % 10) % 10 == numbers.last ? digits : nil
    }

    static func display(_ number: Int) -> String {
        let text = String(number)
        return text.count <= 8 ? String(repeating: "0", count: 8 - text.count) + text : (text.count < 13 ? String(repeating: "0", count: 13 - text.count) + text : text)
    }
}

enum ProductPortions {
    static func make(serving: Double, quantity: String, isLiquid: Bool) -> [Portion] {
        var portions: [Portion] = []
        let total = grams(in: quantity)
        if serving >= 3, serving != 100 { portions.append(Portion(L("1 Portion"), serving)) }
        if let total, total <= 1500, total != serving { portions.append(Portion(isLiquid ? L("1 Flasche oder Packung") : L("1 Packung"), total)) }
        if let total, total >= 200, total <= 1000 { portions.append(Portion(L("Halbe Packung"), (total / 2).rounded())) }
        if isLiquid { portions.append(Portion(L("1 Glas"), 200)) }
        return portions
    }

    /// „6 x 125 g“ → 125 · „1,5 L“ → 1500 · „500g“ → 500
    static func grams(in quantity: String) -> Double? {
        let text = quantity.lowercased().replacingOccurrences(of: ",", with: ".")
        guard let regex = try? NSRegularExpression(pattern: "([0-9]+(?:\\.[0-9]+)?)\\s*(kg|g|ml|cl|dl|l)\\b") else { return nil }
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        guard let match = matches.first, let valueRange = Range(match.range(at: 1), in: text), let unitRange = Range(match.range(at: 2), in: text), let value = Double(text[valueRange]) else { return nil }
        let factor: Double = switch text[unitRange] {
        case "kg", "l": 1000
        case "dl": 100
        case "cl": 10
        default: 1
        }
        let grams = value * factor
        return grams >= 5 && grams <= 20_000 ? grams : nil
    }
}
