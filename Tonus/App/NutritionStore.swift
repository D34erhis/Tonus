import Foundation
import Observation
import OSLog
import TonusCore

/// Zustand der Ernährung: Tagebuch, eigene Lebensmittel und Zugriff auf die Lebensmitteldatenbanken.
@MainActor
@Observable
final class NutritionStore {
    private(set) var day = DayKey.today()
    private(set) var entries: [DiaryEntry] = []
    private(set) var water: [WaterEntry] = []
    /// Auswertung des angezeigten Tages.
    private(set) var summary = NutritionDay(day: .today(), entries: [])
    /// Auswertung von heute für die Übersicht, unabhängig vom angezeigten Tag.
    private(set) var todaySummary = NutritionDay(day: .today(), entries: [])

    private(set) var customFoods: [CustomFood] = []
    private(set) var recipes: [Recipe] = []
    private(set) var templates: [MealTemplate] = []
    private(set) var recent: [DiaryEntry] = []
    /// nil, solange die Datenbank noch geladen wird.
    private(set) var catalog: FoodCatalog?
    private(set) var catalogFailed = false

    let references: ReferenceValues
    @ObservationIgnored var report: (Error) -> Void = { _ in }
    @ObservationIgnored private let store: DocumentStore
    @ObservationIgnored private let online = OpenFoodFactsClient { try await NutritionStore.network.data(for: $0) }
    @ObservationIgnored private var isLoadingCatalog = false

    /// Ohne Cookies, Zwischenspeicher und Zugangsdaten: Es geht nur der Barcode oder Suchbegriff hinaus.
    private static let network: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        return URLSession(configuration: configuration)
    }()

    init(store: DocumentStore, references: ReferenceValues) {
        self.store = store
        self.references = references
    }

    private func attempt(_ work: () throws -> Void) -> Bool {
        do { try work(); return true } catch { report(error); return false }
    }

    // MARK: Laden

    func reload() {
        _ = attempt {
            customFoods = try store.all(CustomFood.self).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            recipes = try store.all(Recipe.self).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            templates = try store.all(MealTemplate.self).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
        show(day)
        updateToday()
    }

    func show(_ day: DayKey) {
        self.day = day
        _ = attempt {
            // Nach dem Eintragen geordnet, damit ein geänderter Eintrag an seinem Platz bleibt.
            entries = try store.fetch(DiaryEntry.self, days: day ... day).sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
            water = try store.fetch(WaterEntry.self, days: day ... day)
            recent = try store.recent(DiaryEntry.self, limit: 240)
        }
        summary = NutritionDay(day: day, entries: entries, water: water)
    }

    private func updateToday() {
        let today = DayKey.today()
        if day == today { todaySummary = summary; return }
        todaySummary = NutritionDay(day: today, entries: (try? store.fetch(DiaryEntry.self, days: today ... today)) ?? [], water: (try? store.fetch(WaterEntry.self, days: today ... today)) ?? [])
    }

    func dayChanged(to today: DayKey) {
        guard todaySummary.day != today else { return }
        // Wer beim Tageswechsel „heute“ offen hatte, sieht danach den neuen Tag.
        if day == todaySummary.day { show(today) }
        updateToday()
    }

    /// Lädt die Lebensmitteldatenbank einmalig im Hintergrund.
    func prepareCatalog() async {
        guard catalog == nil, !isLoadingCatalog else { return }
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }
        let loaded: FoodCatalog? = await Task.detached(priority: .userInitiated) {
            guard let foods = Bundle.main.path(forResource: "foods", ofType: "sqlite"), let products = Bundle.main.path(forResource: "products", ofType: "sqlite") else { return nil }
            return try? FoodCatalog(foodsPath: foods, productsPath: products)
        }.value
        catalog = loaded
        catalogFailed = loaded == nil
    }

    #if DEBUG
    /// Nur für die Vorschau ohne App-Paket.
    func useForPreview(_ catalog: FoodCatalog) { self.catalog = catalog }
    #endif

    // MARK: Suche

    var ownItems: [FoodItem] { customFoods.map(\.item) + recipes.map(\.item) }

    func search(_ text: String) async -> FoodSearchResult {
        await prepareCatalog()
        guard let catalog else { return FoodSearchResult() }
        let own = ownItems
        return await Task.detached(priority: .userInitiated) { catalog.search(text, own: own) }.value
    }

    func searchOnline(_ text: String) async throws -> [FoodItem] { try await online.search(text) }

    /// Eigene Lebensmittel zuerst, dann die mitgelieferten Produkte.
    func localProduct(_ barcode: String) async -> FoodItem? {
        if let own = customFoods.first(where: { $0.barcode == barcode }) { return own.item }
        await prepareCatalog()
        return catalog?.product(barcode: barcode)
    }

    func onlineProduct(_ barcode: String) async throws -> FoodItem { try await online.product(barcode: barcode) }

    func food(code: String) -> FoodItem? { catalog?.food(code: code) }
    func variants(of food: FoodItem) -> [FoodItem] { catalog?.variants(of: food) ?? [] }

    /// Zuletzt gegessen, ohne Doppelte, in dieser Mahlzeit übliche zuerst.
    func suggestions(for mealID: String, limit: Int = 24) -> [DiaryEntry] {
        var seen: Set<String> = []
        var counts: [String: Int] = [:]
        for entry in recent where entry.mealID == mealID { counts[entry.food.id, default: 0] += 1 }
        let unique = recent.filter { $0.food.quality != .estimate && seen.insert($0.food.id).inserted }
        return Array(unique.enumerated().sorted { a, b in
            let x = counts[a.element.food.id] ?? 0, y = counts[b.element.food.id] ?? 0
            return x == y ? a.offset < b.offset : x > y
        }.prefix(limit).map(\.element))
    }

    /// Zuletzt verwendete Menge eines Lebensmittels als Vorschlag.
    func lastEntry(of food: FoodItem) -> DiaryEntry? { recent.first { $0.food.id == food.id } }

    // MARK: Tagebuch

    private func changed(_ day: DayKey) {
        show(self.day)
        if day == .today() || self.day == .today() { updateToday() }
    }

    func add(_ new: [DiaryEntry]) {
        guard let first = new.first, attempt({ try store.save(new) }) else { return }
        changed(first.day)
    }

    func update(_ entry: DiaryEntry) {
        guard attempt({ try store.save(entry) }) else { return }
        changed(entry.day)
    }

    func delete(_ entry: DiaryEntry) {
        guard attempt({ try store.delete(entry) }) else { return }
        changed(entry.day)
    }

    /// Übernimmt eine Mahlzeit eines anderen Tages.
    func copy(mealID: String, from source: DayKey, to target: DayKey) -> Int {
        guard let old = try? store.fetch(DiaryEntry.self, days: source ... source).filter({ $0.mealID == mealID }), !old.isEmpty else { return 0 }
        add(old.map { var entry = $0; entry.id = UUID(); entry.day = target; entry.createdAt = Date(); return entry })
        return old.count
    }

    func entries(on day: DayKey, mealID: String) -> [DiaryEntry] {
        ((try? store.fetch(DiaryEntry.self, days: day ... day)) ?? []).filter { $0.mealID == mealID }
    }

    func addWater(_ milliliters: Double) {
        let entry = WaterEntry(day: day, milliliters: milliliters)
        guard attempt({ try store.save(entry) }) else { return }
        changed(day)
    }

    func removeLastWater() {
        guard let last = water.max(by: { $0.createdAt < $1.createdAt }), attempt({ try store.delete(last) }) else { return }
        changed(day)
    }

    /// Tagesauswertungen eines Zeitraums, auch leere Tage.
    func days(from start: DayKey, to end: DayKey) -> [NutritionDay] {
        let diary = Dictionary(grouping: (try? store.fetch(DiaryEntry.self, days: start ... end)) ?? [], by: \.day)
        let water = Dictionary(grouping: (try? store.fetch(WaterEntry.self, days: start ... end)) ?? [], by: \.day)
        return DayKey.range(from: start, to: end).map { NutritionDay(day: $0, entries: diary[$0] ?? [], water: water[$0] ?? []) }
    }

    // MARK: Eigene Daten

    func save(_ food: CustomFood) {
        guard attempt({ try store.save(food) }) else { return }
        reload()
    }

    func delete(_ food: CustomFood) {
        guard attempt({ try store.delete(food) }) else { return }
        reload()
    }

    func save(_ recipe: Recipe) {
        guard attempt({ try store.save(recipe) }) else { return }
        reload()
    }

    func delete(_ recipe: Recipe) {
        guard attempt({ try store.delete(recipe) }) else { return }
        reload()
    }

    func save(_ template: MealTemplate) {
        guard attempt({ try store.save(template) }) else { return }
        reload()
    }

    func delete(_ template: MealTemplate) {
        guard attempt({ try store.delete(template) }) else { return }
        reload()
    }

    // MARK: Fotos

    var photoMemories: [PhotoMemory] { (try? store.recent(PhotoMemory.self, limit: 300)) ?? [] }

    /// Merkt sich nur Bildmerkmale und die bestätigten Lebensmittel, nicht das Foto.
    func remember(features: Data, items: [RecipeIngredient]) {
        _ = attempt { try store.save(PhotoMemory(day: .today(), features: features, items: items)) }
    }
}
