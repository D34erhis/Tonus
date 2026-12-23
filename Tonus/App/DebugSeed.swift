#if DEBUG
import Foundation
import TonusCore

/// Nur für automatische Oberflächentests und nur in Entwicklungsversionen: startet mit leerem
/// Zwischenspeicher und füllt ihn auf Wunsch mit simulierten Trainings. Im Release nicht enthalten.
@MainActor
enum DebugSeed {
    static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uitest") }
    private static var wantsData: Bool { ProcessInfo.processInfo.arguments.contains("-uitest-data") }
    private static var startTab: AppTab? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-uitest-tab"), arguments.indices.contains(i + 1) else { return nil }
        return AppTab(rawValue: arguments[i + 1])
    }

    static func fillIfRequested(_ app: AppModel) {
        guard isUITest else { return }
        if wantsData { fill(app, catalog: bundledCatalog()) }
        if ProcessInfo.processInfo.arguments.contains("-uitest-dark") { app.updateSettings { $0.appearance = .dark } }
        if let startTab { app.tab = startTab }
    }

    private static func bundledCatalog() -> FoodCatalog? {
        guard let foods = Bundle.main.path(forResource: "foods", ofType: "sqlite"), let products = Bundle.main.path(forResource: "products", ofType: "sqlite") else { return nil }
        return try? FoodCatalog(foodsPath: foods, productsPath: products)
    }

    static func fill(_ app: AppModel, catalog: FoodCatalog?) {
        app.updateProfile {
            $0.name = "Alex"
            $0.age = AgeRecord(years: 27)
            $0.heightCm = 180
            $0.weightKg = 78
            $0.level = .intermediate
            $0.equipment = Equipment.gym
            $0.weekdays = [1, 3, 5]
            $0.daysPerWeek = 3
        }
        app.updateSettings { $0.onboardingDone = true; $0.asksReadiness = false }
        var plan = app.generator.makePlan(PlanRequest(profile: app.profile, seed: 7))
        plan.createdOn = app.today.adding(days: -70)
        plan.weekdays = [1, 3, 5]
        app.save(plan)
        workouts(app, plan)
        if let catalog { diary(app, catalog) }
        app.updateLocal { $0.healthConnected = true }
        app.health.useSample(activity(until: app.today))
        app.reload()
    }

    private static func workouts(_ app: AppModel, _ plan: TrainingPlan) {
        var random = SeededRandom(seed: 42)
        var logs: [WorkoutLog] = []
        var number = 0
        for day in DayKey.range(from: app.today.adding(days: -70), to: app.today.adding(days: -1)) where plan.weekdays.contains(day.weekday()) && random.unit() > 0.12 {
            let session = plan.sessions[number % plan.sessions.count]
            let progress = 1 + Double(number) * 0.006
            let start = Calendar.tonus.date(bySettingHour: 17, minute: 20, second: 0, of: day.date()) ?? day.date()
            let exercises = session.exercises.compactMap { planned -> LoggedExercise? in
                guard let exercise = app.library[planned.exerciseID] else { return nil }
                let weight = (baseWeight(exercise) * progress).rounded(toStep: app.advisor.step(for: exercise))
                let sets = (0 ..< planned.sets).map { i in
                    LoggedSet(weight: exercise.isLoaded ? weight : nil, reps: exercise.tracking.usesReps ? planned.high - (random.unit() < 0.35 ? i : 0) : nil,
                              seconds: exercise.tracking.usesTime ? planned.low * (exercise.tracking == .minutes ? 60 : 1) : nil, reserve: 2, completedAt: start.addingTimeInterval(Double(i) * 180))
                }
                return LoggedExercise(exerciseID: exercise.id, target: planned, sets: sets, effort: .right, technique: .clean)
            }
            logs.append(WorkoutLog(title: session.name, planID: plan.id, plannedSessionID: session.id, startedAt: start, endedAt: start.addingTimeInterval(2700 + random.unit() * 900), exercises: exercises, perceivedEffort: 7))
            number += 1
        }
        app.attempt { try app.store.save(logs) }
    }

    /// Glaubwürdige Ausgangsgewichte für die simulierten Trainings.
    private static func baseWeight(_ exercise: Exercise) -> Double {
        let isLeg = [.squat, .lunge, .hinge, .hipext, .calf].contains(exercise.pattern)
        let isBig = exercise.type == .compound
        func uses(_ item: Equipment) -> Bool { exercise.equipment.contains { $0.contains(item) } }
        if uses(.barbell) { return isLeg ? 70 : isBig ? 50 : 25 }
        if uses(.dumbbell) { return isBig ? (isLeg ? 20 : 18) : 8 }
        if uses(.cable) { return isBig ? 45 : 17.5 }
        return isBig ? (isLeg ? 90 : 45) : 30
    }

    private static func activity(until today: DayKey) -> [ActivityDay] {
        var random = SeededRandom(seed: 11)
        return DayKey.range(from: today.adding(days: -13), to: today).map { day in
            let steps = 6200 + (random.unit() * 5200).rounded()
            return ActivityDay(day: day, steps: steps, walking: steps * 0.74, running: nil, exerciseMinutes: (22 + random.unit() * 40).rounded(), activeEnergy: nil, sleepHours: 6.8 + random.unit() * 1.5, restingHeartRate: (57 + random.unit() * 5).rounded())
        }
    }

    private static func diary(_ app: AppModel, _ catalog: FoodCatalog) {
        let menu: [(meal: String, name: String, amount: Double)] = [
            ("breakfast", "Haferflocken, zart", 60), ("breakfast", "Vollmilch 3,5 %", 200), ("breakfast", "Banane", 120), ("lunch", "Vollkornnudeln, gekocht", 250), ("lunch", "Linsen, gekocht", 150),
            ("dinner", "Vollkornbrot", 90), ("dinner", "Emmentaler", 60), ("dinner", "Paprika, rot", 150), ("snacks", "Magerquark", 150), ("snacks", "Mandeln", 25),
        ]
        var entries: [DiaryEntry] = [], water: [WaterEntry] = []
        for offset in 0 ..< 14 {
            let day = app.today.adding(days: -offset)
            for (i, item) in menu.enumerated() where (offset + i) % 7 != 0 {
                guard let food = catalog.search(item.name).generic.first else { continue }
                entries.append(DiaryEntry(day: day, mealID: item.meal, food: food, amount: item.amount))
            }
            water.append(WaterEntry(day: day, milliliters: 1250 + Double(offset % 3) * 250))
        }
        app.attempt {
            try app.store.save(entries)
            try app.store.save(water)
        }
    }
}
#endif
