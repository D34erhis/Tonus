import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ProductLookupError: Error, Equatable, LocalizedError {
    case notFound, incomplete, offline, server

    public var errorDescription: String? {
        switch self {
        case .notFound: L("Dieses Produkt ist noch nicht erfasst.")
        case .incomplete: L("Für dieses Produkt fehlen die Nährwerte.")
        case .offline: L("Keine Internetverbindung.")
        case .server: L("Open Food Facts antwortet gerade nicht. Versuche es später noch einmal.")
        }
    }
}

/// Zugriff auf die freie Produktdatenbank Open Food Facts. Gesendet werden nur Barcode oder Suchbegriff.
public struct OpenFoodFactsClient: Sendable {
    public typealias Loader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    private let load: Loader
    static let fields = "code,product_name,product_name_de,brands,quantity,serving_quantity,nutriments,categories_tags"

    public init(load: @escaping Loader) { self.load = load }

    static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 12)
        // Open Food Facts bittet Apps um eine eindeutige Kennung.
        request.setValue("Tonus-iOS/1.0 (private, kostenlose Fitness-App)", forHTTPHeaderField: "User-Agent")
        request.httpShouldHandleCookies = false
        return request
    }

    public static func productURL(_ barcode: String) -> URL {
        var c = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json")!
        c.queryItems = [URLQueryItem(name: "fields", value: fields), URLQueryItem(name: "lc", value: "de")]
        return c.url!
    }

    public static func searchURL(_ text: String, page: Int = 1) -> URL {
        var c = URLComponents(string: "https://search.openfoodfacts.org/search")!
        c.queryItems = [URLQueryItem(name: "q", value: text), URLQueryItem(name: "langs", value: "de"), URLQueryItem(name: "page_size", value: "30"),
                        URLQueryItem(name: "page", value: String(page)), URLQueryItem(name: "fields", value: fields)]
        return c.url!
    }

    public func product(barcode: String) async throws -> FoodItem {
        let data = try await fetch(Self.productURL(barcode))
        return try Self.decodeProduct(data, barcode: barcode)
    }

    public func search(_ text: String) async throws -> [FoodItem] { Self.decodeSearch(try await fetch(Self.searchURL(text))) }

    private func fetch(_ url: URL) async throws -> Data {
        let data: Data, response: URLResponse
        do { (data, response) = try await load(Self.request(url)) } catch let error as URLError where error.code == .cancelled { throw CancellationError() } catch is CancellationError { throw CancellationError() } catch { throw ProductLookupError.offline }
        switch (response as? HTTPURLResponse)?.statusCode ?? 200 {
        case 200 ..< 300: return data
        case 404: throw ProductLookupError.notFound
        default: throw ProductLookupError.server
        }
    }

    // MARK: Auswertung

    public static func decodeProduct(_ data: Data, barcode: String) throws -> FoodItem {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ProductLookupError.server }
        guard (root["status"] as? NSNumber)?.intValue != 0, let product = root["product"] as? [String: Any] else { throw ProductLookupError.notFound }
        guard let item = item(product, barcode: barcode) else { throw ProductLookupError.incomplete }
        return item
    }

    public static func decodeSearch(_ data: Data) -> [FoodItem] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let hits = (root["hits"] ?? root["products"]) as? [[String: Any]] else { return [] }
        return hits.compactMap { hit in (hit["code"] as? String).flatMap { item(hit, barcode: $0) } }
    }

    private static func number(_ value: Any?) -> Double? {
        if let n = value as? NSNumber { return n.doubleValue }
        return (value as? String).flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) }
    }

    /// Nährstoffe stehen in Gramm je 100 g; Vitamine und Mineralstoffe werden umgerechnet.
    private static let mapping: [(String, Nutrient, Double)] = [
        ("proteins", .protein, 1), ("carbohydrates", .carbs, 1), ("fat", .fat, 1), ("fiber", .fiber, 1), ("sugars", .sugar, 1), ("starch", .starch, 1), ("saturated-fat", .satFat, 1),
        ("monounsaturated-fat", .monoFat, 1), ("polyunsaturated-fat", .polyFat, 1), ("omega-3-fat", .omega3, 1), ("omega-6-fat", .omega6, 1), ("salt", .salt, 1), ("polyols", .polyols, 1),
        ("lactose", .lactose, 1), ("sodium", .sodium, 1000), ("calcium", .calcium, 1000), ("magnesium", .magnesium, 1000), ("potassium", .potassium, 1000), ("phosphorus", .phosphorus, 1000),
        ("iron", .iron, 1000), ("zinc", .zinc, 1000), ("iodine", .iodine, 1_000_000), ("vitamin-a", .vitA, 1_000_000), ("vitamin-d", .vitD, 1_000_000), ("vitamin-e", .vitE, 1000),
        ("vitamin-k", .vitK, 1_000_000), ("vitamin-c", .vitC, 1000), ("vitamin-b1", .vitB1, 1000), ("vitamin-b2", .vitB2, 1000), ("vitamin-pp", .niacin, 1000), ("vitamin-b6", .vitB6, 1000),
        ("vitamin-b9", .folate, 1_000_000), ("vitamin-b12", .vitB12, 1_000_000), ("biotin", .biotin, 1_000_000), ("pantothenic-acid", .pantothenicAcid, 1000), ("cholesterol", .cholesterol, 1000),
    ]

    static func item(_ product: [String: Any], barcode: String) -> FoodItem? {
        guard let raw = product["nutriments"] as? [String: Any] else { return nil }
        var values: [Nutrient: Double] = [:]
        for (key, nutrient, factor) in mapping {
            if let value = number(raw[key + "_100g"]), value >= 0 { values[nutrient] = value * factor }
        }
        if let volume = number(raw["alcohol_100g"]), volume > 0 { values[.alcohol] = volume * 0.789 }
        if let kcal = number(raw["energy-kcal_100g"]) { values[.kcal] = kcal } else if let kj = number(raw["energy-kj_100g"]) ?? number(raw["energy_100g"]) { values[.kcal] = kj / 4.184 }
        guard let kcal = values[.kcal], (0 ... 905).contains(kcal), let fat = values[.fat], let carbs = values[.carbs], let protein = values[.protein], fat + carbs + protein <= 105 else { return nil }
        let name = [product["product_name_de"], product["product_name"]].compactMap { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
        guard let name else { return nil }
        let brand: String? = if let text = product["brands"] as? String { text.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } } else {
            (product["brands"] as? [String])?.first.map { tag in
                let plain = tag.split(separator: ":").last.map(String.init) ?? tag
                return plain.contains(" ") || plain != plain.lowercased() ? plain : plain.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
            }
        }
        let tags = (product["categories_tags"] as? [String]) ?? []
        let quantity = (product["quantity"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        let category = category(for: tags)
        let isLiquid = category == .getraenke || quantity.lowercased().range(of: "[0-9]\\s*(ml|cl|l)\\b", options: .regularExpression) != nil
        return FoodItem(ref: .product(barcode: barcode), name: name, brand: brand?.isEmpty == true ? nil : brand, detail: quantity.isEmpty ? nil : quantity, category: category, isLiquid: isLiquid,
                        per100: NutrientProfile(values), portions: ProductPortions.make(serving: number(product["serving_quantity"]) ?? 0, quantity: quantity, isLiquid: isLiquid), quality: .community)
    }

    private static func category(for tags: [String]) -> FoodCategory {
        let table: [(String, FoodCategory)] = [("en:beverages", .getraenke), ("en:plant-based-milk", .pflanzlich), ("en:meat-alternatives", .pflanzlich), ("en:cheeses", .kaese), ("en:eggs", .ei),
                                               ("en:breakfast-cereals", .fruehstueck), ("en:breads", .brot), ("en:sausages", .wurst), ("en:hams", .wurst), ("en:meats", .fleisch), ("en:seafood", .fisch), ("en:fishes", .fisch),
                                               ("en:nuts", .nuesse), ("en:sweet-snacks", .suess), ("en:chocolates", .suess), ("en:desserts", .suess), ("en:sweet-spreads", .suess), ("en:salty-snacks", .snacks), ("en:snacks", .snacks),
                                               ("en:soups", .suppen), ("en:sauces", .sossen), ("en:condiments", .sossen), ("en:meals", .gerichte), ("en:cereals-and-potatoes", .getreide), ("en:legumes", .huelsenfruechte),
                                               ("en:fats", .fette), ("en:fruits", .obst), ("en:vegetables", .gemuese), ("en:dairies", .milch)]
        let set = Set(tags)
        return table.first { set.contains($0.0) }?.1 ?? .sonstiges
    }
}
