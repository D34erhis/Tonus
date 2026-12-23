import XCTest
@testable import TonusCore

final class SupportTests: XCTestCase {
    func testDayArithmeticAcrossYearAndClockChange() {
        XCTAssertEqual(DayKey(value: 20261231).adding(days: 1), DayKey(value: 20270101))
        XCTAssertEqual(DayKey(value: 20260328).adding(days: 2), DayKey(value: 20260330))
        XCTAssertEqual(DayKey(value: 20261024).days(until: DayKey(value: 20261026)), 2)
        XCTAssertEqual(DayKey(value: 20240228).adding(days: 1), DayKey(value: 20240229))
    }

    func testWeekStartsOnMonday() {
        let wednesday = DayKey(value: 20261223)
        XCTAssertEqual(wednesday.weekday(), 3)
        XCTAssertEqual(wednesday.startOfWeek(), DayKey(value: 20261221))
        XCTAssertEqual(DayKey(value: 20261227).startOfWeek(), DayKey(value: 20261221))
    }

    func testGermanNumbers() {
        XCTAssertEqual(Fmt.number(1234.5), "1.234,5")
        XCTAssertEqual(Fmt.number(60), "60")
        XCTAssertEqual(Fmt.number(0.996, digits: 2), "1")
        XCTAssertEqual(Fmt.number(-2.25, digits: 2), "−2,25")
        XCTAssertEqual(Fmt.kg(62.5), "62,5 kg")
        XCTAssertEqual(Fmt.seconds(95), "1:35")
        XCTAssertEqual(Fmt.minutes(65), "1 Std. 5 Min.")
        XCTAssertEqual(Fmt.list(["A", "B", "C"]), "A, B und C")
    }

    func testSearchFolding() {
        XCTAssertEqual("Süß-Kartoffel, gekocht".searchFolded, "suss kartoffel gekocht")
        XCTAssertEqual("  Crème fraîche ".searchFolded, "creme fraiche")
    }

    func testAgeAdvancesByItself() {
        XCTAssertEqual(AgeRecord(years: 16, recordedOn: DayKey.ago(800)).current(), 18)
        XCTAssertEqual(AgeRecord(years: 16, recordedOn: DayKey.ago(100)).current(), 16)
    }

    func testActivityLevelUsesTheHigherSignal() {
        XCTAssertNil(ActivityLevel.classify(dailySteps: nil, weeklyMinutes: nil))
        XCTAssertEqual(ActivityLevel.classify(dailySteps: 3200, weeklyMinutes: nil), .low)
        XCTAssertEqual(ActivityLevel.classify(dailySteps: 7499, weeklyMinutes: 0), .some)
        XCTAssertEqual(ActivityLevel.classify(dailySteps: 7500, weeklyMinutes: nil), .active)
        XCTAssertEqual(ActivityLevel.classify(dailySteps: 4000, weeklyMinutes: 320), .high)
        XCTAssertNotEqual(ActivityLevel.recommendation(age: 15), ActivityLevel.recommendation(age: 30))
        XCTAssertEqual(ActivityLevel.recommendation(age: nil), ActivityLevel.recommendation(age: 40))
    }

    func testMuscleSummaryGroups() {
        XCTAssertEqual([Muscle.chestUpper, .chestMid, .chestLower, .triceps].summary, "Brust, Trizeps")
        XCTAssertEqual([Muscle.quads, .hamstrings].summary, "Quadrizeps, Beinbeuger")
    }
}

final class LibraryTests: XCTestCase {
    func testDatabaseIsCompleteAndConsistent() {
        XCTAssertGreaterThanOrEqual(library.all.count, 200)
        XCTAssertEqual(Set(library.all.map(\.id)).count, library.all.count)
        for e in library.all {
            XCTAssertFalse(e.primary.isEmpty, e.id)
            XCTAssertTrue(Set(e.primary).isDisjoint(with: e.secondary), e.id)
            XCTAssertTrue((3 ... 5).contains(e.steps.count), e.id)
            XCTAssertGreaterThanOrEqual(e.mistakes.count, 2, e.id)
            XCTAssertFalse(e.safety.isEmpty || e.summary.isEmpty || e.cue.isEmpty || e.breathing.isEmpty, e.id)
            XCTAssertFalse(e.equipment.isEmpty, e.id)
            if let id = e.easier { XCTAssertNotNil(library[id], "\(e.id) → \(id)") }
            if let id = e.harder { XCTAssertNotNil(library[id], "\(e.id) → \(id)") }
        }
        for muscle in Muscle.allCases { XCTAssertGreaterThanOrEqual(library.all.filter { $0.primary.contains(muscle) }.count, 3, muscle.rawValue) }
    }

    func testSearchAndFilters() {
        var filter = ExerciseFilter()
        filter.text = "bankdr"
        XCTAssertTrue(library.search(filter).first?.name.hasPrefix("Bankdrücken") == true)
        filter.text = "deadlift"
        XCTAssertTrue(library.search(filter).contains { $0.id == "deadlift_barbell" })
        filter = ExerciseFilter(); filter.muscles = [.biceps]; filter.equipment = [.dumbbell]; filter.difficulties = [.beginner]
        let hits = library.search(filter)
        XCTAssertFalse(hits.isEmpty)
        XCTAssertTrue(hits.allSatisfy { $0.allMuscles.contains(.biceps) && $0.allEquipment.contains(.dumbbell) && $0.difficulty == .beginner })
        XCTAssertTrue(hits.first!.primary.contains(.biceps))
    }

    func testAlternativesRespectEquipmentAndLimits() {
        let bench = library["bench_press_barbell"]!
        let profile = makeProfile(equipment: [.dumbbell], limits: [.shoulder])
        let options = library.alternatives(for: bench, profile: profile)
        XCTAssertFalse(options.isEmpty)
        for e in options {
            XCTAssertTrue(e.isAvailable(with: [.dumbbell]), e.id)
            XCTAssertLessThan(e.stressLevel(.shoulder), 2, e.id)
        }
        for e in library.all where e.type != .cardio && e.type != .mobility {
            XCTAssertFalse(library.alternatives(for: e, profile: makeProfile(level: .advanced)).isEmpty, e.id)
        }
    }
}

final class PersistenceTests: XCTestCase {
    func testRoundTripAndQueries() throws {
        let store = try DocumentStore(path: ":memory:")
        var profile = UserProfile(); profile.name = "Mia"; profile.age = AgeRecord(years: 17); profile.equipment = [.band]
        try store.save(profile)
        XCTAssertEqual(try store.fetch(UserProfile.self, id: "me"), profile)
        let logs = [makeWorkout(10, [("push_up", [(nil, 10, 2)])]), makeWorkout(3, [("push_up", [(nil, 11, 2)])]), makeWorkout(1, [("squat_goblet", [(20, 10, 2)])])]
        try store.save(logs)
        XCTAssertEqual(try store.all(WorkoutLog.self).map(\.id), logs.map(\.id))
        XCTAssertEqual(try store.fetch(WorkoutLog.self, days: .ago(4) ... .today()).count, 2)
        XCTAssertEqual(try store.recent(WorkoutLog.self, limit: 1).first?.id, logs[2].id)
        try store.delete(logs[0])
        XCTAssertEqual(try store.count(WorkoutLog.self), 2)
        XCTAssertNil(try store.fetch(WorkoutLog.self, id: logs[0].id.uuidString))
    }

    func testBackupRestoresEverythingExceptDeviceState() throws {
        let a = try DocumentStore(path: ":memory:"), b = try DocumentStore(path: ":memory:")
        var settings = AppSettings(); settings.onboardingDone = true; settings.meals.append(MealSlot(id: "x", name: "Zweites Frühstück", symbol: "sun.max"))
        try a.save(settings)
        var local = LocalState(); local.appLock = true; try a.save(local)
        let workout = makeWorkout(2, [("bench_press_dumbbell", [(20, 10, 2), (20, 9, 1)])])
        try a.save(workout)
        let apple = catalog.food(code: "F110100")!
        let entry = DiaryEntry(day: .today(), mealID: "snacks", food: apple, amount: 150, portionLabel: "1 mittelgroßer Apfel", portionCount: 1)
        try a.save(entry)
        let data = try Backup.encode(a.records())
        XCTAssertEqual(try b.merge(Backup.decode(data)), 3)
        XCTAssertEqual(try b.fetch(AppSettings.self, id: "app"), settings)
        XCTAssertNil(try b.fetch(LocalState.self, id: "device"))
        XCTAssertEqual(try b.all(WorkoutLog.self).first?.exercises, workout.exercises)
        XCTAssertEqual(try b.all(DiaryEntry.self).first?.food.name, apple.name)
        XCTAssertThrowsError(try Backup.decode(Data("{}".utf8))) { XCTAssertEqual($0 as? BackupError, .notABackup) }
    }

    func testMergeKeepsNewestAndPropagatesDeletion() throws {
        let a = try DocumentStore(path: ":memory:"), b = try DocumentStore(path: ":memory:")
        let old = Date(timeIntervalSinceNow: -1000), new = Date()
        var food = CustomFood(name: "Mein Müsli", per100: NutrientProfile([.kcal: 380]))
        try a.save(food, at: old)
        try b.merge(a.records())
        food.name = "Mein Müsli (neu)"
        try b.save(food, at: new)
        XCTAssertEqual(try a.merge(b.records()), 1)
        XCTAssertEqual(try a.all(CustomFood.self).first?.name, "Mein Müsli (neu)")
        XCTAssertEqual(try a.merge(b.records()), 0)
        try a.delete(food, at: new.addingTimeInterval(5))
        try b.merge(a.records())
        XCTAssertEqual(try b.count(CustomFood.self), 0)
        try b.save(food, at: new.addingTimeInterval(1))
        try b.merge(a.records())
        XCTAssertEqual(try b.count(CustomFood.self), 0, "Die spätere Löschung gewinnt.")
    }

    func testEraseAndUnreadableDocuments() throws {
        let store = try DocumentStore(path: ":memory:")
        try store.save(makeWorkout(1, [("push_up", [(nil, 10, 2)])]))
        try store.merge([DocumentRecord(kind: "workout", id: "kaputt", day: 20261201, updated: Date().timeIntervalSince1970, isDeleted: false, body: Data("{\"x\":1}".utf8))])
        XCTAssertEqual(try store.all(WorkoutLog.self).count, 1)
        try store.eraseEverything()
        XCTAssertTrue(try store.records().isEmpty)
    }

    /// Einstellungen und Profil überstehen fehlende Felder (ältere Fassung) und fremde Werte (neuere Fassung).
    func testDefaultsFillGapsInOtherVersions() throws {
        let store = try DocumentStore(path: ":memory:")
        XCTAssertEqual(try store.load(AppSettings.self), AppSettings())
        let older = #"{"onboardingDone":true,"barbellStep":1.25,"meals":[{"id":"x","name":"Pause","symbol":"sun.max","isHidden":false}]}"#
        let newer = #"{"name":"Mia","level":"legendary","daysPerWeek":5,"hologram":{"a":1},"equipment":["band"]}"#
        for (kind, id, body) in [("settings", "app", older), ("profile", "me", newer)] {
            try store.merge([DocumentRecord(kind: kind, id: id, day: nil, updated: Date().timeIntervalSince1970, isDeleted: false, body: Data(body.utf8))])
        }
        let settings = try store.load(AppSettings.self)
        XCTAssertTrue(settings.onboardingDone)
        XCTAssertEqual(settings.barbellStep, 1.25)
        XCTAssertEqual(settings.meals.map(\.name), ["Pause"])
        XCTAssertEqual(settings.plates, AppSettings().plates)
        let profile = try store.load(UserProfile.self)
        XCTAssertEqual(profile.name, "Mia")
        XCTAssertEqual(profile.daysPerWeek, 5)
        XCTAssertEqual(profile.equipment, [.band])
        XCTAssertEqual(profile.level, UserProfile().level)
    }

    /// Eine Sicherung aus der ersten Fassung muss für immer lesbar bleiben.
    /// Neu schreiben (nur bewusst): TONUS_WRITE_FIXTURE=1 swift test --filter FormatOne
    func testFormatOneStaysReadable() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/sicherung-v1.json")
        if ProcessInfo.processInfo.environment["TONUS_WRITE_FIXTURE"] == "1" {
            let store = try DocumentStore(path: ":memory:"), profile = makeProfile()
            try store.save(profile); try store.save(AppSettings())
            var plan = PlanGenerator(library: library, settings: AppSettings()).makePlan(PlanRequest(profile: profile, seed: 1))
            plan.isActive = true
            try store.save(plan)
            try store.save(makeWorkout(2, [("bench_press_barbell", [(60, 10, 2), (60, 9, 1)]), ("push_up", [(nil, 15, 3)])]))
            let oats = catalog.food(code: "F110100")!
            try store.save(DiaryEntry(day: .today(), mealID: "breakfast", food: oats, amount: 150, portionLabel: "1 Stück", portionCount: 1, amountLow: 100, amountHigh: 200))
            try store.save(WaterEntry(day: .today(), milliliters: 250))
            try store.save(CustomFood(name: "Eigenes", per100: NutrientProfile([.kcal: 100, .protein: 5])))
            try store.save(Recipe(name: "Rezept", servings: 2, ingredients: [RecipeIngredient(food: oats, amount: 300)]))
            try store.save(MealTemplate(name: "Vorlage", items: [RecipeIngredient(food: oats, amount: 100)]))
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Backup.encode(store.records()).write(to: file)
        }
        let store = try DocumentStore(path: ":memory:")
        XCTAssertEqual(try store.merge(Backup.decode(Data(contentsOf: file))), 9)
        XCTAssertEqual(try store.load(UserProfile.self).ageBand, .adult)
        let plan = try XCTUnwrap(store.all(TrainingPlan.self).first)
        XCTAssertFalse(plan.sessions.isEmpty)
        XCTAssertTrue(plan.sessions.flatMap(\.exercises).allSatisfy { library[$0.exerciseID] != nil }, "Übungen dürfen nicht verschwinden")
        XCTAssertEqual(try store.all(WorkoutLog.self).first?.workSetCount, 3)
        XCTAssertEqual(try store.all(DiaryEntry.self).first?.amountHigh, 200)
        XCTAssertEqual(try store.all(WaterEntry.self).count, 1)
        XCTAssertEqual(try store.all(CustomFood.self).count, 1)
        XCTAssertEqual(try store.all(Recipe.self).first?.ingredients.count, 1)
        XCTAssertEqual(try store.all(MealTemplate.self).count, 1)
    }

    func testCSVEscapesAndUsesGermanNumbers() throws {
        var log = makeWorkout(1, [("bench_press_barbell", [(62.5, 8, 2)])])
        log.title = "Push; schwer"
        let text = String(decoding: Backup.workoutsCSV([log], library: library), as: UTF8.self)
        XCTAssertTrue(text.contains("\"Push; schwer\""))
        XCTAssertTrue(text.contains("62,5;8"))
        let entry = DiaryEntry(day: .today(), mealID: "lunch", food: catalog.food(code: "F110100")!, amount: 1234)
        XCTAssertTrue(String(decoding: Backup.diaryCSV([entry], meals: MealSlot.defaults), as: UTF8.self).contains(";Mittagessen;"))
    }
}
