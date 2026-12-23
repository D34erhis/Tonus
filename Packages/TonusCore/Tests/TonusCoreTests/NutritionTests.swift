import XCTest
@testable import TonusCore

final class FoodCatalogTests: XCTestCase {
    func testEverydaySearchesFindTheObvious() {
        let expected = [
            "apfel": "Apfel", "banane": "Banane", "ei": "Ei", "haferflocken": "Haferflocken, zart", "milch": "Vollmilch 3,5 %", "reis": "Reis, gekocht", "nudeln": "Nudeln, gekocht",
            "brötchen": "Brötchen", "semmel": "Brötchen", "möhre": "Karotte", "quark": "Magerquark", "hähnchenbrust": "Hähnchenbrust", "lachs": "Lachs", "döner": "Döner", "pizza": "Pizza",
            "kaffee": "Kaffee, schwarz", "wasser": "wasser", "skyr": "Skyr", "tofu": "Tofu", "linsen": "Linsen", "olivenöl": "Olivenöl", "butter": "Butter", "käsespätzle": "Käsespätzle",
        ]
        for (query, name) in expected {
            let top = catalog.search(query).generic.prefix(3).map(\.name)
            XCTAssertTrue(top.contains { $0.localizedCaseInsensitiveContains(name) }, "\(query): \(top)")
        }
        print("Suche:", expected.keys.sorted().map { "\($0) → \(catalog.search($0).generic.first?.name ?? "–")" }.joined(separator: " | "))
    }

    func testTyposAndCompounds() {
        XCTAssertTrue(catalog.search("bannane").generic.contains { $0.name == "Banane" })
        XCTAssertTrue(catalog.search("brokoli").generic.contains { $0.name.hasPrefix("Brokkoli") })
        XCTAssertTrue(catalog.search("frischkäse").generic.contains { $0.name.contains("Frischkäse") })
    }

    func testReferenceFoodHasPlausibleNutrients() {
        let apple = catalog.food(code: "F110100")!
        XCTAssertEqual(apple.per100.amount(.kcal), 60, accuracy: 15)
        XCTAssertGreaterThan(apple.per100.values.count, 35)
        XCTAssertFalse(apple.portions.isEmpty)
        // Vitamin B6 liegt im BLS in µg vor und muss in mg ankommen.
        let banana = catalog.search("banane").generic.first!
        XCTAssertTrue((0.05 ... 0.8).contains(banana.per100.amount(.vitB6)), "\(banana.per100.amount(.vitB6))")
    }

    func testOfficialNameOnlyWhenItAddsSomething() {
        XCTAssertNil(FoodCatalog.detail("Hafer Flocken", for: "Haferflocken, zart"))
        XCTAssertNil(FoodCatalog.detail("Banane roh", for: "Banane"))
        XCTAssertEqual(FoodCatalog.detail("Weizenmischbrot", for: "Mischbrot"), "Weizenmischbrot")
    }

    func testOfflineProducts() {
        XCTAssertGreaterThan(catalog.productCount, 200_000)
        let nutella = catalog.product(barcode: "4008400402222")!
        XCTAssertEqual(nutella.name, "Nutella"); XCTAssertEqual(nutella.per100.amount(.kcal), 539, accuracy: 2); XCTAssertEqual(nutella.per100.amount(.fat), 30.9, accuracy: 0.11)
        XCTAssertNil(catalog.product(barcode: "4008400402223"), "falsche Prüfziffer")
        let hits = catalog.search("skyr vanille").products
        XCTAssertGreaterThan(hits.count, 5)
        XCTAssertTrue(hits.prefix(5).allSatisfy { $0.name.searchFolded.contains("skyr") })
        XCTAssertEqual(catalog.search("4008400402222").products.first?.name, "Nutella")
    }

    func testSearchIsFast() {
        let start = Date()
        for query in ["m", "mi", "mil", "milc", "milch", "vollkornbrot", "protein riegel", "xyzabc"] { _ = catalog.search(query) }
        XCTAssertLessThan(Date().timeIntervalSince(start), 6)
    }

    func testSourcesOfNutrients() {
        let calcium = catalog.sources(of: .calcium)
        XCTAssertGreaterThanOrEqual(calcium.count, 4)
        XCTAssertTrue(calcium.allSatisfy { $0.per100.amount(.calcium) > 60 })
        for nutrient in [Nutrient.calcium, .iron, .fiber, .iodine, .vitD] {
            let names = catalog.sources(of: nutrient).map(\.shortName)
            XCTAssertEqual(Set(names).count, names.count, "doppelte Beispiele für \(nutrient)")
            XCTAssertFalse(names.contains { $0.isEmpty || $0.contains(",") })
        }
    }

    func testVariantsOfferOtherPreparations() throws {
        let potato = try XCTUnwrap(catalog.food(code: "K110132"))
        let names = catalog.variants(of: potato).map(\.name)
        print("INFO Varianten Kartoffel:", names)
        XCTAssertFalse(names.contains(potato.name))
        XCTAssertEqual(Set(names).count, names.count)
        XCTAssertTrue(names.contains { $0.contains("roh") }, "\(names)")
        XCTAssertTrue(names.contains("Bratkartoffeln"), "\(names)")
        for code in ["V416172", "F110100"] {
            let food = try XCTUnwrap(catalog.food(code: code))
            print("INFO Varianten \(food.name):", catalog.variants(of: food).map(\.name))
            XCTAssertFalse(catalog.variants(of: food).isEmpty)
        }
    }

    func testBarcodesAndQuantities() {
        XCTAssertNotNil(Barcode.normalize("4008400402222")); XCTAssertNotNil(Barcode.normalize("20005733")); XCTAssertNil(Barcode.normalize("12345")); XCTAssertNil(Barcode.normalize("Apfel 12345678"))
        XCTAssertEqual(ProductPortions.grams(in: "6 x 125 g"), 125); XCTAssertEqual(ProductPortions.grams(in: "1,5 L"), 1500); XCTAssertEqual(ProductPortions.grams(in: "500g"), 500); XCTAssertNil(ProductPortions.grams(in: "6 Stück"))
    }
}

final class NutritionLogicTests: XCTestCase {
    func testOpenFoodFactsDecoding() throws {
        let json = #"{"status":1,"product":{"product_name":"Oat Drink","product_name_de":"Haferdrink","brands":"Test, Zweitmarke","quantity":"1 l","serving_quantity":"200","categories_tags":["en:beverages"],"nutriments":{"energy-kj_100g":192,"fat_100g":1.5,"carbohydrates_100g":"6.7","proteins_100g":1,"fiber_100g":0.8,"salt_100g":0.1,"calcium_100g":0.12,"vitamin-b12_100g":3.8e-7}}}"#
        let item = try OpenFoodFactsClient.decodeProduct(Data(json.utf8), barcode: "4000000000000")
        XCTAssertEqual(item.name, "Haferdrink"); XCTAssertEqual(item.brand, "Test"); XCTAssertTrue(item.isLiquid); XCTAssertEqual(item.category, .getraenke)
        XCTAssertEqual(item.per100.amount(.kcal), 45.9, accuracy: 0.1); XCTAssertEqual(item.per100.amount(.calcium), 120, accuracy: 0.01); XCTAssertEqual(item.per100.amount(.vitB12), 0.38, accuracy: 0.001)
        XCTAssertThrowsError(try OpenFoodFactsClient.decodeProduct(Data(#"{"status":0}"#.utf8), barcode: "1")) { XCTAssertEqual($0 as? ProductLookupError, .notFound) }
        XCTAssertThrowsError(try OpenFoodFactsClient.decodeProduct(Data(#"{"status":1,"product":{"product_name":"X","nutriments":{}}}"#.utf8), barcode: "1")) { XCTAssertEqual($0 as? ProductLookupError, .incomplete) }
        let hits = OpenFoodFactsClient.decodeSearch(Data(#"{"hits":[{"code":"1","product_name":"Zarte Haferflocken","brands":["xx:k-classic"],"nutriments":{"energy-kcal_100g":375,"fat_100g":7,"carbohydrates_100g":59,"proteins_100g":14}}]}"#.utf8))
        XCTAssertEqual(hits.first?.brand, "K Classic")
    }

    func testLabelParserReadsTypicalTables() {
        let a = LabelParser.parse(["Durchschnittliche Nährwerte pro 100 g", "Brennwert 1520 kJ / 362 kcal", "Fett 7,0 g", "davon gesättigte Fettsäuren 1,3 g", "Kohlenhydrate 58,7 g", "davon Zucker 0,7 g", "Ballaststoffe 10 g", "Eiweiß 13,5 g", "Salz 0,02 g"])
        XCTAssertTrue(a.isUsable); XCTAssertFalse(a.needsReview); XCTAssertFalse(a.isLiquid)
        XCTAssertEqual(a.profile[.kcal], 362); XCTAssertEqual(a.profile[.fat], 7); XCTAssertEqual(a.profile[.satFat], 1.3); XCTAssertEqual(a.profile[.carbs], 58.7); XCTAssertEqual(a.profile[.sugar], 0.7); XCTAssertEqual(a.profile[.protein], 13.5); XCTAssertEqual(a.profile[.salt], 0.02)
        // Spaltenweise erkannter Text mit Lesefehlern
        let b = LabelParser.parse(["je 100 ml", "Energie", "192 kJ/46 kcal", "Fett", "1,5 g", "davon gesättigte", "O,2 g", "Kohlenhydrate", "6 ,7 g", "davon Zucker", "3,3 g", "Eiweiß", "1,0 g", "Salz", "0,10 g", "Calcium", "120 mg", "Vitamin B12", "0,38 µg"])
        XCTAssertTrue(b.isLiquid); XCTAssertEqual(b.profile[.kcal], 46); XCTAssertEqual(b.profile[.satFat], 0.2); XCTAssertEqual(b.profile[.carbs], 6.7); XCTAssertEqual(b.profile[.calcium] ?? 0, 120, accuracy: 0.001); XCTAssertEqual(b.profile[.vitB12] ?? 0, 0.38, accuracy: 0.001)
        XCTAssertTrue(LabelParser.parse(["Fett 60 g", "Kohlenhydrate 20 g", "Eiweiß 10 g", "Brennwert 200 kcal"]).needsReview)
        XCTAssertFalse(LabelParser.parse(["Zutaten: Wasser, Hafer"]).isUsable)
    }

    func testDaySummaryAndCoverage() {
        let apple = catalog.food(code: "F110100")!
        let product = catalog.product(barcode: "4008400402222")!
        let entries = [DiaryEntry(day: .today(), mealID: "breakfast", food: product, amount: 20), DiaryEntry(day: .today(), mealID: "snacks", food: apple, amount: 150, amountLow: 100, amountHigh: 200)]
        let day = NutritionDay(day: .today(), entries: entries, water: [WaterEntry(day: .today(), milliliters: 250)])
        XCTAssertEqual(day.total.amount(.kcal), 539 * 0.2 + apple.per100.amount(.kcal) * 1.5, accuracy: 1)
        XCTAssertEqual(day.drinks, 250)
        XCTAssertEqual(day.coverage(of: .protein), 1, accuracy: 0.001)
        XCTAssertLessThan(day.coverage(of: .vitC), 0.8)
        XCTAssertNotNil(day.energyRange)
        XCTAssertEqual(day.byMeal.count, 2)
    }

    func testRecipesAndTemplates() {
        let oats = catalog.search("haferflocken").generic.first!, milk = catalog.search("vollmilch").generic.first!
        let recipe = Recipe(name: "Porridge", servings: 2, cookedWeight: 400, ingredients: [RecipeIngredient(food: oats, amount: 100), RecipeIngredient(food: milk, amount: 400)])
        let total = oats.per100.amount(.kcal) + milk.per100.amount(.kcal) * 4
        XCTAssertEqual(recipe.item.per100.amount(.kcal), total / 4, accuracy: 0.5)
        XCTAssertEqual(recipe.item.portions.first?.grams, 200)
    }

    func testReferenceValuesFollowAge() throws {
        let references = try ReferenceValues.bundled()
        var teen = makeProfile(age: 16); teen.weightKg = 60; teen.nutrientReference = .male
        XCTAssertEqual(references.value(for: .calcium, profile: teen)?.low, 1200)
        XCTAssertEqual(references.value(for: .calcium, profile: makeProfile(age: 30))?.low, 1000)
        XCTAssertEqual(references.value(for: .iron, profile: makeProfile(age: 30))?.low, 16, "ohne Angabe der höhere Wert")
        XCTAssertEqual(references.value(for: .protein, profile: teen)?.low, 54)
        XCTAssertNil(references.value(for: .protein, profile: teen)?.high)
        // Eiweiß bei Erwachsenen: außerhalb des Normalgewichts zählt das Gewicht mit BMI 22 (Beispiel der DGE: 1,70 m und 80 kg, etwa 50 g).
        var adult = UserProfile(); adult.age = AgeRecord(years: 40)
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.low, 57)
        adult.weightKg = 80
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.low, 64)
        adult.heightCm = 170
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.low, 51)
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.high, 116)
        adult.heightCm = 185
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.low, 64)
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.high, 128)
        adult.weightKg = nil
        XCTAssertEqual(references.value(for: .protein, profile: adult)?.low, 60)
        teen.weightKg = nil
        XCTAssertNotNil(references.value(for: .protein, profile: teen)?.low)
        XCTAssertNil(references.value(for: .kcal, profile: teen), "kein Kalorienziel")
        XCTAssertEqual(references.value(for: .copper, profile: teen)?.high, 1.5)
        XCTAssertEqual(references.drinks(for: teen), 1530)
        for nutrient in Nutrient.allCases { if let r = references.value(for: nutrient, profile: teen) { XCTAssertGreaterThan(r.low, 0, nutrient.rawValue) } }
    }

    func testReviewIsGentleAndNeedsData() throws {
        let references = try ReferenceValues.bundled()
        let bread = catalog.search("mischbrot").generic.first!
        func day(_ ago: Int, _ grams: Double) -> NutritionDay {
            NutritionDay(day: .ago(ago), entries: (0 ..< 4).map { DiaryEntry(day: .ago(ago), mealID: $0 % 2 == 0 ? "breakfast" : "dinner", food: bread, amount: grams) })
        }
        XCTAssertTrue(NutritionReview(days: [day(1, 100)], profile: makeProfile(age: 16), references: references).low.isEmpty)
        let review = NutritionReview(days: (1 ... 5).map { day($0, 80) }, profile: makeProfile(age: 16), references: references)
        XCTAssertTrue(review.low.contains { $0.nutrient == .calcium })
        XCTAssertTrue(review.notes.contains { $0.contains("wächst") })
        XCTAssertFalse(review.notes.contains { $0.contains("kcal") }, "keine Kalorienvorgaben")
    }

    // MARK: Fotoerkennung

    /// Begriffe, wie sie die Bilderkennung von Apple für echte Fotos geliefert hat.
    private func names(_ labels: [String: Double], file: StaticString = #filePath, line: UInt = #line) throws -> [String] {
        let mapper = try PhotoFoodMapper.bundled()
        let matches = mapper.matches(in: [.init(area: 1, labels: labels.map { ($0.key, $0.value) })])
        return try matches.map { try XCTUnwrap(catalog.food(code: $0.code), "Kein Lebensmittel für \($0.label)", file: file, line: line).name }
    }

    func testPhotoDishHidesItsParts() throws {
        XCTAssertEqual(try names(["food": 0.97, "meat": 0.95, "hamburger": 0.95, "cheese": 0.94, "sesame": 0.91, "vegetable": 0.55, "lettuce": 0.55, "bread": 0.22]), ["Cheeseburger"])
        XCTAssertEqual(try names(["sushi": 0.93, "seafood": 0.88, "salmon": 0.88, "rice": 0.19]), ["Sushi mit Lachs"])
        XCTAssertEqual(try names(["tomato": 0.94, "caprese": 0.92, "cheese": 0.5, "vegetable": 0.94]), ["Tomate-Mozzarella"])
        XCTAssertEqual(Set(try names(["soup": 0.85, "tomato": 0.81, "vegetable": 0.85, "salad": 0.51, "cucumber": 0.17, "bread": 0.3, "carrot": 0.3])), ["Gemüsesuppe", "Gemischter Salat mit Essig-Öl-Dressing", "Mischbrot"])
    }

    func testPhotoPrefersTheNarrowerTerm() throws {
        XCTAssertEqual(try names(["bread": 0.95, "croissant": 0.95]), ["Croissant"])
        XCTAssertEqual(try names(["fruit": 0.52, "citrus_fruit": 0.52, "lemon": 0.52]), ["Zitrone"])
        XCTAssertEqual(try names(["dessert": 0.86, "candy": 0.94, "chocolate": 0.94]), ["Vollmilchschokolade"])
        XCTAssertEqual(try names(["rice": 0.92, "biryani": 0.25]), ["Reis, gekocht"], "Der Unterbegriff ist deutlich unsicherer")
        XCTAssertEqual(try names(["nut": 0.98, "cashew": 0.9, "almond": 0.7, "peanut": 0.6]), ["Studentenfutter"])
        XCTAssertEqual(try names(["fruit": 0.4]), ["Obstsalat"], "Allein bleibt der Sammelbegriff als Vorschlag")
    }

    func testPhotoKeepsOnlyOneOfSimilarThings() throws {
        XCTAssertEqual(try names(["coffee": 0.96, "tea_drink": 0.7]), ["Kaffee, schwarz"])
        XCTAssertEqual(try names(["apple": 0.97, "mango": 0.55, "fruit": 0.97]), ["Apfel"])
    }

    func testPhotoAmountsAreRanges() throws {
        let mapper = try PhotoFoodMapper.bundled()
        let match = try XCTUnwrap(mapper.matches(in: [.init(area: 1, labels: [("pizza", 0.6)]), .init(area: 0.3, labels: [("pizza", 0.7), ("table", 0.9)])]).first)
        XCTAssertLessThan(match.low, match.grams)
        XCTAssertGreaterThan(match.high, match.grams)
        XCTAssertEqual(match.confidence, 0.73, accuracy: 0.001)
        XCTAssertGreaterThan(match.others.count, 3)
        XCTAssertTrue(mapper.matches(in: [.init(area: 1, labels: [("table", 0.9), ("food", 0.8)])]).isEmpty)
    }

    func testEveryPhotoTermHasFoods() throws {
        let table = try PhotoFoodMapper.bundled().table
        for (label, rule) in table.labels { for code in [rule.code] + (rule.others ?? []) { XCTAssertNotNil(catalog.food(code: code), "\(label): \(code)") } }
        for pair in table.pairs { XCTAssertNotNil(catalog.food(code: pair.rule.code)); XCTAssertNotNil(table.labels[pair.dish]) }
        for (child, parent) in table.broader { XCTAssertNotNil(table.labels[child]); XCTAssertNotNil(table.labels[parent]) }
    }
}

final class ProgressTests: XCTestCase {
    func testWeeksStreakAndRecords() {
        var logs: [WorkoutLog] = []
        for week in 0 ..< 6 {
            for day in [1, 3] {
                let weight: Double = 50 + Double(6 - week) * 2.5
                logs.append(makeWorkout(week * 7 + day + 7, [("bench_press_barbell", [(weight, 8, 2)]), ("push_up", [(nil, 16 - week, 2)])]))
            }
        }
        let stats = ProgressStats(workouts: logs, library: library)
        XCTAssertEqual(stats.totalSessions, 12)
        XCTAssertEqual(stats.weeks(10).reduce(0) { $0 + $1.sessions }, 12)
        XCTAssertGreaterThanOrEqual(stats.weekStreak(goal: 1), 0)
        let bench = stats.records(for: library["bench_press_barbell"]!)
        XCTAssertEqual(bench.first?.value, 65); XCTAssertEqual(bench.first?.text, "65 kg × 8")
        XCTAssertEqual(stats.series(.topWeight, exerciseID: "bench_press_barbell").count, 12)
        XCTAssertEqual(stats.setsPerMuscle(from: .ago(60), to: .today())[.chestMid], 24)
        XCTAssertEqual(stats.trackedExercises().count, 2)
        let better = makeWorkout(0, [("bench_press_barbell", [(70, 5, 1)]), ("squat_goblet", [(20, 10, 2)])])
        let records = ProgressStats(workouts: logs + [better], library: library).newRecords(in: better)
        XCTAssertEqual(records.map(\.exerciseID), ["bench_press_barbell"], "Das erste Mal ist kein Rekord.")
    }

    func testVolumeCountsHelpersHalfAndChestOnce() {
        let bench = library["barbell-bench-press"] ?? library.all.first { $0.primary.contains(.chestMid) && $0.type == .compound }!
        let volume = TrainingVolume.sets([(bench, 4)])
        XCTAssertEqual(volume[.chestMid], 4)
        XCTAssertNil(volume[.chestUpper]); XCTAssertNil(volume[.chestLower])
        for helper in bench.secondary where helper.group != .chest { XCTAssertEqual(volume[helper], 2) }
        XCTAssertFalse(TrainingVolume.muscles.contains(.chestUpper))
        // Aufwärmen und Dehnen zählen nicht als Umfang.
        let stretch = library.all.first { $0.type == .mobility }!
        XCTAssertTrue(TrainingVolume.sets([(stretch, 3)]).isEmpty)
    }

    func testPlanVolumeFollowsTrainingDays() {
        let profile = makeProfile(days: 3)
        var plan = PlanGenerator(library: library, settings: AppSettings()).makePlan(PlanRequest(profile: profile, seed: 3))
        let full = TrainingVolume.weeklySets(of: plan, library: library)
        plan.weekdays = Array(plan.weekdays.prefix(1))
        let reduced = TrainingVolume.weeklySets(of: plan, library: library)
        for (muscle, sets) in full { XCTAssertEqual(reduced[muscle] ?? 0, sets / Double(plan.sessions.count), accuracy: 0.001) }
    }

    func testWeekStreakCountsFullWeeks() {
        let monday = DayKey.today().startOfWeek()
        var logs: [WorkoutLog] = []
        for week in 1 ... 4 {
            for day in 0 ..< 3 {
                let date = monday.adding(days: -7 * week + day * 2).at(hour: 18)
                logs.append(WorkoutLog(title: "x", startedAt: date, endedAt: date.addingTimeInterval(3600)))
            }
        }
        let stats = ProgressStats(workouts: logs, library: library)
        XCTAssertEqual(stats.weekStreak(goal: 3), 4)
        XCTAssertEqual(stats.consistency(goal: 3) ?? 0, 1, accuracy: 0.001)
        XCTAssertEqual(stats.averageRestDays() ?? 0, 1.3, accuracy: 0.3)
    }
}
