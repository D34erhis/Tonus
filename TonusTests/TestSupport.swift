import Foundation
@testable import Tonus
import TonusCore
import XCTest

/// Frisches Modell mit leerer Datenbank im Zwischenspeicher.
@MainActor
func makeModel(at url: URL? = nil) throws -> AppModel {
    let file = url ?? FileManager.default.temporaryDirectory.appendingPathComponent("tonus-test-\(UUID().uuidString).sqlite")
    return AppModel(store: try DocumentStore(path: file.path), library: try ExerciseLibrary.bundled(), references: try ReferenceValues.bundled())
}

extension AppModel {
    /// Profil mit voller Ausrüstung und aktivem Plan.
    func prepareForTests(level: TrainingLevel = .intermediate, days: Int = 3) {
        updateProfile {
            $0.age = AgeRecord(years: 30)
            $0.weightKg = 78
            $0.level = level
            $0.equipment = Equipment.gym
            $0.daysPerWeek = days
            $0.weekdays = TrainingRules.weekdays(for: days)
        }
        save(generator.makePlan(PlanRequest(profile: profile, seed: 3)))
    }
}

extension ActiveWorkout {
    /// Erledigt alle offenen Sätze der angezeigten Übung mit den vorgeschlagenen oder gegebenen Werten.
    func finishCurrentExercise(weight: Double = 40, reserve: Int = 2) {
        guard let id = current?.id else { return }
        while let set = log.exercises.first(where: { $0.id == id })?.sets.first(where: { !$0.isDone }) {
            if let position = log.exercises.firstIndex(where: { $0.id == id }), index != position { go(to: position) }
            edit(set.id) {
                if currentExercise?.tracking.usesWeight == true { $0.weight = $0.weight ?? weight }
                $0.reserve = reserve
            }
            complete(set.id)
            endRest()
        }
    }
}
