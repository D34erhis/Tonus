import Foundation
import XCTest
@testable import TonusCore

let library: ExerciseLibrary = try! ExerciseLibrary.bundled()

func makeProfile(age: Int? = 30, level: TrainingLevel = .intermediate, days: Int = 3, minutes: Int = 60, equipment: Set<Equipment> = Equipment.gym, styles: Set<TrainingStyle> = [.muscle], limits: Set<Joint> = []) -> UserProfile {
    var p = UserProfile()
    p.age = age.map { AgeRecord(years: $0) }
    p.level = level; p.daysPerWeek = days; p.minutesPerSession = minutes; p.equipment = equipment; p.styles = styles; p.limitations = limits
    p.weekdays = TrainingRules.weekdays(for: days)
    return p
}

extension DayKey {
    static func ago(_ days: Int) -> DayKey { DayKey.today().adding(days: -days) }
    func at(hour: Int) -> Date { date().addingTimeInterval(Double(hour - 12) * 3600) }
}

func makeWorkout(_ daysAgo: Int, _ exercises: [(String, [(Double?, Int, Int?)])], effort: Int? = 7, target: ClosedRange<Int> = 8 ... 12, technique: TechniqueFeedback? = .clean, feedback: EffortFeedback? = nil, planID: UUID? = nil, sessionID: UUID? = nil) -> WorkoutLog {
    let start = DayKey.ago(daysAgo).at(hour: 17)
    return WorkoutLog(title: "Test", planID: planID, plannedSessionID: sessionID, startedAt: start, endedAt: start.addingTimeInterval(3000), exercises: exercises.map { id, sets in
        LoggedExercise(exerciseID: id, target: PlannedExercise(exerciseID: id, sets: sets.count, low: target.lowerBound, high: target.upperBound, rest: 90),
                       sets: sets.map { LoggedSet(weight: $0.0, reps: $0.1, reserve: $0.2, completedAt: start) }, effort: feedback, technique: technique)
    }, perceivedEffort: effort)
}

/// Lebensmitteldatenbanken aus dem App-Ordner.
let catalog: FoodCatalog = {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let data = root.appendingPathComponent("Tonus/Resources/Data")
    return try! FoodCatalog(foodsPath: data.appendingPathComponent("foods.sqlite").path, productsPath: data.appendingPathComponent("products.sqlite").path)
}()
