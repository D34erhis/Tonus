import Foundation
@testable import Tonus
import TonusCore

/// Beispielzustände für die Vorschau, mit denselben Testdaten wie die Oberflächentests.
@MainActor
enum PreviewData {
    static var databases = URL(fileURLWithPath: ".")

    static func empty() throws -> AppModel {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("vorschau-\(UUID().uuidString).sqlite")
        return AppModel(store: try DocumentStore(path: file.path), library: try ExerciseLibrary.bundled(), references: try ReferenceValues.bundled())
    }

    static func filled() async throws -> AppModel {
        let app = try empty()
        let catalog = try FoodCatalog(foodsPath: databases.appendingPathComponent("foods.sqlite").path, productsPath: databases.appendingPathComponent("products.sqlite").path)
        DebugSeed.fill(app, catalog: catalog)
        app.nutrition.useForPreview(catalog)
        return app
    }

    static func startWorkout(_ app: AppModel, resting: Bool = false) {
        app.start(app.nextSession!, planID: app.activePlan!.id)
        let workout = app.active!
        workout.go(to: 0)
        for _ in 0 ..< (resting ? 2 : 4) {
            guard let set = workout.openSet else { break }
            workout.edit(set.id) { $0.reserve = 2 }
            workout.complete(set.id)
            if !resting || workout.doneSets < 2 { workout.endRest() }
        }
    }

    static func tracked(_ app: AppModel) -> Exercise { app.stats.trackedExercises().first { $0.exercise.tracking == .weightReps }!.exercise }
}
