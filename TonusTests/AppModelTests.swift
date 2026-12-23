@testable import Tonus
import TonusCore
import XCTest

@MainActor
final class AppModelTests: XCTestCase {
    func testNewPlanReplacesActiveOne() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let first = try XCTUnwrap(app.activePlan)
        app.save(app.generator.makePlan(PlanRequest(profile: app.profile, split: .custom, muscles: [.biceps], seed: 1)))
        XCTAssertEqual(app.plans.filter(\.isActive).count, 1)
        XCTAssertNotEqual(app.activePlan?.id, first.id)
        app.delete(try XCTUnwrap(app.activePlan))
        XCTAssertNil(app.activePlan)
        XCTAssertEqual(app.plans.count, 1)
    }

    func testCustomExerciseCanBeEditedWithoutRenaming() async throws {
        let app = try makeModel()
        app.saveCustom(Exercise(id: "own-1", name: "Türrahmenrudern", pattern: .hpull, type: .compound, region: .upper, primary: [.lats], tracking: .bodyweightReps, isCustom: true))
        app.saveCustom(Exercise(id: "own-1", name: "Türrahmenrudern", pattern: .hpull, type: .compound, region: .upper, primary: [.upperBack], tracking: .bodyweightReps, isCustom: true))
        XCTAssertEqual(app.library["own-1"]?.primary, [.upperBack])
        XCTAssertEqual(app.settings.customExercises.count, 1)
        app.reload()
        XCTAssertEqual(app.library["own-1"]?.primary, [.upperBack])
        app.deleteCustom(try XCTUnwrap(app.library["own-1"]))
        XCTAssertNil(app.library["own-1"])
    }

    func testCoachSuggestionIsAppliedAndNotRepeated() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let plan = try XCTUnwrap(app.activePlan)
        let planned = try XCTUnwrap(plan.sessions[0].exercises.first { app.library[$0.exerciseID]?.easier != nil || app.library[$0.exerciseID]?.difficulty != .beginner } ?? plan.sessions[0].exercises.first)
        for day in [6, 3] {
            let start = Date().addingTimeInterval(Double(-day) * 86_400)
            let sets = (0 ..< 3).map { _ in LoggedSet(weight: 60, reps: 4, reserve: 0, completedAt: start) }
            app.finish(WorkoutLog(title: "Test", planID: plan.id, plannedSessionID: plan.sessions[0].id, startedAt: start, endedAt: start.addingTimeInterval(2400), exercises: [LoggedExercise(exerciseID: planned.exerciseID, target: planned, sets: sets, effort: .tooHard)]))
        }
        guard let suggestion = app.suggestions.first(where: { if case .swapExercise = $0.action { true } else { false } }) else { return XCTFail("Kein Tauschvorschlag nach zwei zu schweren Einheiten") }
        app.apply(suggestion)
        XCTAssertFalse(try XCTUnwrap(app.activePlan).sessions[0].exercises.contains { $0.exerciseID == planned.exerciseID })
        XCTAssertFalse(app.suggestions.contains { $0.id == suggestion.id })
        XCTAssertEqual(app.activePlan?.id, plan.id, "Der Plan bleibt derselbe und damit auch die Reihenfolge")
    }

    func testBackupRoundTripAndErase() async throws {
        let app = try makeModel()
        app.prepareForTests()
        app.updateSettings { $0.onboardingDone = true; $0.glassMilliliters = 330 }
        app.updateLocal { $0.appLock = true }
        app.nutrition.addWater(500)
        let backup = try app.makeBackup(password: nil)
        XCTAssertFalse(String(decoding: backup, as: UTF8.self).contains("appLock"), "Gerätezustand gehört nicht in die Sicherung")

        app.eraseEverything(includingSyncFile: false)
        XCTAssertFalse(app.settings.onboardingDone)
        XCTAssertTrue(app.plans.isEmpty)
        XCTAssertEqual(app.nutrition.summary.drinks, 0)
        XCTAssertFalse(app.local.appLock)
        XCTAssertEqual(try app.store.records().count, 0)

        XCTAssertGreaterThan(try app.restore(backup, password: nil), 0)
        XCTAssertEqual(app.settings.glassMilliliters, 330)
        XCTAssertNotNil(app.activePlan)
        XCTAssertEqual(app.nutrition.summary.drinks, 500)
        XCTAssertThrowsError(try app.restore(Data("Hallo".utf8), password: nil))
    }

    func testDashboardStates() async throws {
        let app = try makeModel()
        XCTAssertNil(app.nextSession)
        app.prepareForTests(days: 6)
        XCTAssertNotNil(app.nextTrainingDay)
        XCTAssertFalse(app.trainedToday)
        app.updateSettings { $0.hiddenCards = [.activity] }
        XCTAssertFalse(app.settings.visibleCards.contains(.activity))
    }
}
