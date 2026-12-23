@testable import Tonus
import TonusCore
import XCTest

@MainActor
final class NutritionStoreTests: XCTestCase {
    private func food(_ name: String, kcal: Double, drink: Bool = false) -> FoodItem {
        CustomFood(name: name, category: drink ? .getraenke : .sonstiges, isLiquid: drink, per100: NutrientProfile([.kcal: kcal, .protein: 10, .carbs: 20, .fat: 5])).item
    }

    func testDiaryDayAndCopy() async throws {
        let app = try makeModel(), store = app.nutrition
        let today = DayKey.today(), yesterday = today.adding(days: -1)
        let bread = food("Brot", kcal: 240)
        store.add([DiaryEntry(day: yesterday, mealID: "breakfast", food: bread, amount: 100), DiaryEntry(day: yesterday, mealID: "lunch", food: bread, amount: 50)])
        XCTAssertEqual(store.summary.entryCount, 0, "Gestern zählt nicht für heute")
        XCTAssertEqual(store.copy(mealID: "breakfast", from: yesterday, to: today), 1)
        XCTAssertEqual(store.todaySummary.total.amount(.kcal), 240, accuracy: 0.01)
        XCTAssertEqual(store.copy(mealID: "dinner", from: yesterday, to: today), 0)
        var entry = try XCTUnwrap(store.entries.first)
        entry.amount = 200
        store.update(entry)
        XCTAssertEqual(store.summary.total.amount(.kcal), 480, accuracy: 0.01)
        store.show(yesterday)
        XCTAssertEqual(store.entries.count, 2)
        XCTAssertEqual(store.todaySummary.total.amount(.kcal), 480, accuracy: 0.01, "Die Übersicht zeigt weiter heute")
        store.show(today)
        store.delete(entry)
        XCTAssertEqual(store.todaySummary.entryCount, 0)
    }

    func testWaterAndDrinks() async throws {
        let store = try makeModel().nutrition
        store.addWater(250)
        store.addWater(500)
        store.add([DiaryEntry(day: .today(), mealID: "drinks", food: food("Apfelschorle", kcal: 25, drink: true), amount: 300)])
        XCTAssertEqual(store.summary.drinks, 1050)
        store.removeLastWater()
        XCTAssertEqual(store.summary.drinks, 550)
    }

    func testSuggestionsPreferTheSameMeal() async throws {
        let store = try makeModel().nutrition
        let oats = food("Haferflocken", kcal: 370), rice = food("Reis", kcal: 130)
        store.add((1 ... 3).map { DiaryEntry(day: DayKey.today().adding(days: -$0), mealID: "breakfast", food: oats, amount: 60) })
        store.add([DiaryEntry(day: .today(), mealID: "lunch", food: rice, amount: 180)])
        XCTAssertEqual(store.suggestions(for: "breakfast").first?.food.name, "Haferflocken")
        XCTAssertEqual(store.suggestions(for: "lunch").first?.food.name, "Reis")
        XCTAssertEqual(store.suggestions(for: "breakfast").count, 2, "Jedes Lebensmittel nur einmal")
        XCTAssertEqual(store.lastEntry(of: oats)?.amount, 60)
    }

    func testOwnFoodsRecipesAndTemplates() async throws {
        let app = try makeModel(), store = app.nutrition
        let own = CustomFood(name: "Omas Brot", barcode: "4008400402222", per100: NutrientProfile([.kcal: 250]))
        store.save(own)
        store.save(Recipe(name: "Auflauf", servings: 4, ingredients: [RecipeIngredient(food: own.item, amount: 400)]))
        store.save(MealTemplate(name: "Frühstück", items: [RecipeIngredient(food: own.item, amount: 80)]))
        XCTAssertEqual(store.ownItems.map(\.name), ["Omas Brot", "Auflauf"])
        XCTAssertEqual(store.ownItems.last?.portions.first?.grams, 100)
        app.reload()
        XCTAssertEqual(store.templates.first?.nutrients.amount(.kcal) ?? 0, 200, accuracy: 0.01)
        store.delete(own)
        XCTAssertEqual(store.customFoods.count, 0)
        XCTAssertEqual(store.recipes.first?.total.amount(.kcal) ?? 0, 1000, accuracy: 0.01, "Rezepte behalten ihre Zutaten")
    }

    func testPhotoCandidateKeepsItsUncertainty() async throws {
        let rice = FoodItem(ref: .quick(UUID()), name: "Reis, gekocht", category: .getreide, per100: NutrientProfile([.kcal: 130]), quality: .estimate)
        var candidate = PhotoCandidate(food: rice, amount: 200, low: 120, high: 280, confidence: 0.4)
        candidate.scale(by: PortionSize.large.rawValue)
        XCTAssertEqual(candidate.amount, 280)
        XCTAssertEqual(candidate.low, 168); XCTAssertEqual(candidate.high, 392)
        // Kleinstmengen am Regler dürfen die Spanne nicht verschieben.
        candidate.amount = 5
        candidate.amount = 200
        XCTAssertEqual(candidate.low, 120); XCTAssertEqual(candidate.high, 280)
        XCTAssertEqual(candidate.entry.amountLow, 120)
        let weighed = PhotoCandidate(food: rice, amount: 180)
        XCTAssertNil(weighed.entry.amountLow); XCTAssertNil(weighed.entry.amountHigh)
    }
}
