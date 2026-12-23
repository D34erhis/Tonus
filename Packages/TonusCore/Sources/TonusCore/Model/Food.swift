import Foundation

public enum FoodCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case obst, gemuese, kartoffeln, brot, getreide, milch, kaese, ei, fleisch, wurst, fisch, huelsenfruechte, nuesse, fette, suess, snacks
    case gerichte, suppen, sossen, getraenke, fruehstueck, pflanzlich, gewuerze, sonstiges

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .obst: L("Obst")
        case .gemuese: L("Gemüse")
        case .kartoffeln: L("Kartoffeln")
        case .brot: L("Brot")
        case .getreide: L("Getreide und Nudeln")
        case .milch: L("Milchprodukte")
        case .kaese: L("Käse")
        case .ei: L("Eier")
        case .fleisch: L("Fleisch")
        case .wurst: L("Wurst")
        case .fisch: L("Fisch")
        case .huelsenfruechte: L("Hülsenfrüchte")
        case .nuesse: L("Nüsse und Samen")
        case .fette: L("Öle und Fette")
        case .suess: L("Süßes und Gebäck")
        case .snacks: L("Knabbereien")
        case .gerichte: L("Gerichte")
        case .suppen: L("Suppen und Eintöpfe")
        case .sossen: L("Soßen")
        case .getraenke: L("Getränke")
        case .fruehstueck: L("Frühstück")
        case .pflanzlich: L("Pflanzliche Alternativen")
        case .gewuerze: L("Gewürze")
        case .sonstiges: L("Sonstiges")
        }
    }
}

/// Eindeutige Herkunft eines Lebensmittels.
public enum FoodRef: Hashable, Sendable, Codable {
    /// Bundeslebensmittelschlüssel (Code und laufende Nummer in der Datenbank).
    case generic(code: String, id: Int)
    /// Produkt mit Barcode (Open Food Facts).
    case product(barcode: String)
    /// Vom Nutzer angelegt.
    case custom(UUID)
    case recipe(UUID)
    /// Freie Eingabe ohne gespeichertes Lebensmittel.
    case quick(UUID)

    public init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let ref = FoodRef(text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unbekannter Verweis: \(text)"))
        }
        self = ref
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }

    public var key: String {
        switch self {
        case let .generic(code, id): "bls:\(code):\(id)"
        case let .product(barcode): "off:\(barcode)"
        case let .custom(id): "own:\(id.uuidString)"
        case let .recipe(id): "rec:\(id.uuidString)"
        case let .quick(id): "qck:\(id.uuidString)"
        }
    }

    public init?(_ key: String) {
        let parts = key.split(separator: ":").map(String.init)
        guard parts.count >= 2 else { return nil }
        switch parts[0] {
        case "bls": self = .generic(code: parts[1], id: parts.count > 2 ? Int(parts[2]) ?? 0 : 0)
        case "off": self = .product(barcode: parts[1])
        case "own": guard let id = UUID(uuidString: parts[1]) else { return nil }; self = .custom(id)
        case "rec": guard let id = UUID(uuidString: parts[1]) else { return nil }; self = .recipe(id)
        case "qck": guard let id = UUID(uuidString: parts[1]) else { return nil }; self = .quick(id)
        default: return nil
        }
    }
}

/// Woher die Werte stammen, für einen ehrlichen Hinweis zur Genauigkeit.
public enum DataQuality: String, Codable, Sendable {
    case reference, community, own, estimate

    public var title: String {
        switch self {
        case .reference: L("Nationale Nährstoffdatenbank (BLS 4.0)")
        case .community: L("Open Food Facts, von Nutzern erfasst")
        case .own: L("Eigene Angaben")
        case .estimate: L("Schätzung")
        }
    }
}

public struct Portion: Codable, Hashable, Sendable {
    public var label: String
    public var grams: Double

    public init(_ label: String, _ grams: Double) { self.label = label; self.grams = grams }
}

public struct FoodItem: Identifiable, Codable, Hashable, Sendable {
    public var ref: FoodRef
    public var name: String
    public var brand: String?
    public var detail: String?
    public var category: FoodCategory
    /// Mengen in Millilitern statt Gramm.
    public var isLiquid: Bool
    public var per100: NutrientProfile
    public var portions: [Portion]
    public var quality: DataQuality

    public var id: String { ref.key }

    public init(ref: FoodRef, name: String, brand: String? = nil, detail: String? = nil, category: FoodCategory = .sonstiges, isLiquid: Bool = false, per100: NutrientProfile, portions: [Portion] = [], quality: DataQuality) {
        self.ref = ref; self.name = name; self.brand = brand; self.detail = detail; self.category = category
        self.isLiquid = isLiquid; self.per100 = per100; self.portions = portions; self.quality = quality
    }

    public var unit: String { isLiquid ? "ml" : "g" }

    /// Name ohne Zubereitung, etwa „Lachs“ statt „Lachs, gebraten“.
    public var shortName: String { name.prefix { $0 != "," }.trimmingCharacters(in: .whitespaces) }

    public func nutrients(for amount: Double) -> NutrientProfile { per100.scaled(by: amount / 100) }

    /// Getränke zählen zur Trinkmenge (Suppen und Milch nicht).
    public var countsAsDrink: Bool { category == .getraenke }
}

public struct CustomFood: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var brand: String?
    public var barcode: String?
    public var category: FoodCategory
    public var isLiquid: Bool
    public var per100: NutrientProfile
    public var portions: [Portion]

    public init(id: UUID = UUID(), name: String = "", brand: String? = nil, barcode: String? = nil, category: FoodCategory = .sonstiges, isLiquid: Bool = false, per100: NutrientProfile = .init(), portions: [Portion] = []) {
        self.id = id; self.name = name; self.brand = brand; self.barcode = barcode; self.category = category
        self.isLiquid = isLiquid; self.per100 = per100; self.portions = portions
    }

    public var item: FoodItem {
        FoodItem(ref: .custom(id), name: name, brand: brand, category: category, isLiquid: isLiquid, per100: per100, portions: portions, quality: .own)
    }
}

public struct RecipeIngredient: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var food: FoodItem
    public var amount: Double

    public init(id: UUID = UUID(), food: FoodItem, amount: Double) { self.id = id; self.food = food; self.amount = amount }
}

public struct Recipe: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var servings: Double
    /// Gewicht nach dem Kochen, falls gewogen. Sonst gilt die Summe der Zutaten.
    public var cookedWeight: Double?
    public var ingredients: [RecipeIngredient]
    public var steps: String?

    public init(id: UUID = UUID(), name: String = "", servings: Double = 2, cookedWeight: Double? = nil, ingredients: [RecipeIngredient] = [], steps: String? = nil) {
        self.id = id; self.name = name; self.servings = servings; self.cookedWeight = cookedWeight; self.ingredients = ingredients; self.steps = steps
    }

    public var rawWeight: Double { ingredients.reduce(0) { $0 + $1.amount } }
    public var weight: Double { max(1, cookedWeight ?? rawWeight) }
    public var total: NutrientProfile { ingredients.reduce(NutrientProfile()) { $0 + $1.food.nutrients(for: $1.amount) } }

    public var item: FoodItem {
        let per100 = total.scaled(by: 100 / weight)
        let serving = weight / max(1, servings)
        return FoodItem(ref: .recipe(id), name: name, category: .gerichte, per100: per100, portions: [Portion(L("1 Portion"), serving.rounded())], quality: .own)
    }
}

// MARK: - Tagebuch

public struct MealSlot: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    /// Name eines SF Symbols.
    public var symbol: String
    public var isHidden: Bool

    public init(id: String, name: String, symbol: String, isHidden: Bool = false) {
        self.id = id; self.name = name; self.symbol = symbol; self.isHidden = isHidden
    }

    public static let breakfast = MealSlot(id: "breakfast", name: L("Frühstück"), symbol: "sun.horizon")
    public static let lunch = MealSlot(id: "lunch", name: L("Mittagessen"), symbol: "sun.max")
    public static let dinner = MealSlot(id: "dinner", name: L("Abendessen"), symbol: "moon")
    public static let snacks = MealSlot(id: "snacks", name: L("Snacks"), symbol: "carrot")
    public static let drinks = MealSlot(id: "drinks", name: L("Getränke"), symbol: "cup.and.saucer")
    public static let defaults = [breakfast, lunch, dinner, snacks, drinks]
    public static let builtInIDs = Set(defaults.map(\.id))
}

public struct DiaryEntry: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var day: DayKey
    public var mealID: String
    public var createdAt: Date
    public var food: FoodItem
    public var amount: Double
    public var portionLabel: String?
    public var portionCount: Double?
    /// Plausible Spanne der Menge bei Schätzungen (Foto).
    public var amountLow: Double?
    public var amountHigh: Double?

    public init(id: UUID = UUID(), day: DayKey, mealID: String, createdAt: Date = Date(), food: FoodItem, amount: Double, portionLabel: String? = nil, portionCount: Double? = nil, amountLow: Double? = nil, amountHigh: Double? = nil) {
        self.id = id; self.day = day; self.mealID = mealID; self.createdAt = createdAt; self.food = food; self.amount = amount
        self.portionLabel = portionLabel; self.portionCount = portionCount; self.amountLow = amountLow; self.amountHigh = amountHigh
    }

    public var nutrients: NutrientProfile { food.nutrients(for: amount) }
    public var isEstimate: Bool { amountLow != nil || food.quality == .estimate }

    public var amountText: String {
        let grams = "\(Fmt.number(amount, digits: amount < 10 ? 1 : 0)) \(food.unit)"
        guard let label = portionLabel, let count = portionCount else { return grams }
        return count == 1 ? "\(label) (\(grams))" : "\(Fmt.number(count, digits: 2)) × \(label) (\(grams))"
    }
}

/// Wasser zum schnellen Eintragen.
public struct WaterEntry: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var day: DayKey
    public var createdAt: Date
    public var milliliters: Double

    public init(id: UUID = UUID(), day: DayKey, createdAt: Date = Date(), milliliters: Double) {
        self.id = id; self.day = day; self.createdAt = createdAt; self.milliliters = milliliters
    }
}

/// Gespeicherte Zusammenstellung, die sich mit einem Tipp eintragen lässt.
public struct MealTemplate: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var items: [RecipeIngredient]

    public init(id: UUID = UUID(), name: String, items: [RecipeIngredient]) { self.id = id; self.name = name; self.items = items }

    public var nutrients: NutrientProfile { items.reduce(NutrientProfile()) { $0 + $1.food.nutrients(for: $1.amount) } }
}
