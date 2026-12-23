@testable import Tonus
import TonusCore
import XCTest

@MainActor
final class WorkoutFlowTests: XCTestCase {
    func testWholeWorkoutFromPlanToCoach() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let plan = try XCTUnwrap(app.activePlan), session = try XCTUnwrap(app.nextSession)
        app.start(session, planID: plan.id)
        let workout = try XCTUnwrap(app.active)
        XCTAssertTrue(app.showsWorkout)
        XCTAssertEqual(workout.log.exercises.count, session.exercises.count)
        XCTAssertEqual(workout.isWarmup, !session.warmup.isEmpty)
        workout.goToNext()
        XCTAssertEqual(workout.index, 0)

        for position in workout.log.exercises.indices {
            workout.go(to: position)
            workout.finishCurrentExercise()
        }
        XCTAssertTrue(workout.isComplete)
        let log = workout.finished(effort: 7, note: "Gut", end: Date())
        XCTAssertEqual(log.workSetCount, session.totalSets)
        app.finish(log)
        XCTAssertNil(app.active)
        XCTAssertEqual(app.workouts.count, 1)
        XCTAssertNotEqual(app.nextSession?.id, session.id, "Nach der ersten Einheit folgt die nächste")
        XCTAssertEqual(app.stats.totalSessions, 1)
        XCTAssertFalse(app.coach.exercises.isEmpty)
    }

    func testRestStartsAndNewWeightAppliesToFollowingSets() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let press = try XCTUnwrap(app.library["bench_barbell"] ?? app.library.all.first { $0.tracking == .weightReps && $0.type == .compound })
        let planned = PlannedExercise(exerciseID: press.id, sets: 3, low: 8, high: 10, rest: 120)
        app.start(PlannedSession(name: "Test", focus: press.primary, exercises: [planned], minutes: 20), planID: nil)
        let workout = try XCTUnwrap(app.active)
        let first = try XCTUnwrap(workout.openSet)
        XCTAssertNil(first.weight, "Ohne Erfahrung gibt es keinen erfundenen Gewichtsvorschlag")
        workout.edit(first.id) { $0.weight = 50 }
        XCTAssertEqual(workout.current?.sets.compactMap(\.weight), [50, 50, 50])
        workout.complete(first.id)
        let rest = try XCTUnwrap(workout.rest)
        XCTAssertEqual(rest.end.timeIntervalSince(rest.start), 120, accuracy: 0.5)
        XCTAssertEqual(workout.justDone, first.id)
        workout.extendRest(by: 15)
        XCTAssertEqual(try XCTUnwrap(workout.rest).end.timeIntervalSince(rest.start), 135, accuracy: 0.5)
        workout.extendRest(by: -200)
        XCTAssertNil(workout.rest, "Weniger als null beendet die Pause")
        workout.stopTimers()
    }

    func testSupersetAlternates() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let ids = app.library.all.filter { $0.tracking == .bodyweightReps }.prefix(2).map(\.id)
        let exercises = ids.map { PlannedExercise(exerciseID: $0, sets: 2, low: 8, high: 10, rest: 60, superset: 1) }
        app.start(PlannedSession(name: "Wechsel", focus: [], exercises: exercises, minutes: 10), planID: nil)
        let workout = try XCTUnwrap(app.active)
        var order: [Int] = []
        while let set = workout.openSet, order.count < 10 {
            order.append(workout.index)
            workout.complete(set.id)
            if order.count == 1 { XCTAssertNil(workout.rest, "Zwischen den Partnern keine Pause") }
            workout.endRest()
        }
        XCTAssertEqual(order, [0, 1, 0, 1])
        XCTAssertTrue(workout.isComplete)
    }

    func testSwapInsidePairKeepsAlternating() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let some = app.library.all.filter { $0.tracking == .bodyweightReps }
        let exercises = some.prefix(2).map { PlannedExercise(exerciseID: $0.id, sets: 3, low: 8, high: 10, rest: 60, superset: 1) }
        app.start(PlannedSession(name: "Wechsel", focus: [], exercises: Array(exercises), minutes: 10), planID: nil)
        let workout = try XCTUnwrap(app.active)
        workout.complete(try XCTUnwrap(workout.openSet).id)
        workout.complete(try XCTUnwrap(workout.openSet).id)
        workout.endRest()
        XCTAssertEqual(workout.index, 0)
        workout.swap(to: some[5])
        XCTAssertEqual(workout.currentExercise?.id, some[5].id)
        let partner = try XCTUnwrap(workout.partnerIndex)
        XCTAssertEqual(workout.log.exercises[partner].exerciseID, some[1].id, "Das Paar läuft mit der neuen Übung weiter")
    }

    func testPlannedWeightStaysWhenAthleteInsists() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let session = try XCTUnwrap(app.nextSession)
        app.start(session, planID: app.activePlan?.id)
        app.active?.goToNext()
        for _ in session.exercises { app.active?.finishCurrentExercise(); app.active?.goToNext() }
        let log = try XCTUnwrap(app.active).finished(effort: 6, note: nil, end: Date())
        app.finish(log)
        let tired = ReadinessCheck(energy: 1, sleep: 1, freshness: 2)
        func weight(_ adapts: Bool) -> Double {
            app.start(session, planID: nil, readiness: tired, adaptsLoad: adapts)
            let result = app.active!.log.exercises.flatMap(\.sets).filter { $0.kind == .work }.compactMap(\.weight).reduce(0, +)
            app.discard(app.active!.log)
            return result
        }
        let reduced = weight(true), planned = weight(false)
        XCTAssertGreaterThan(planned, reduced)
    }

    func testDeletedOwnExerciseDoesNotLeaveAnEmptyPage() async throws {
        let app = try makeModel()
        app.prepareForTests()
        let real = try XCTUnwrap(app.library.all.first { $0.isLoaded })
        let exercises = [PlannedExercise(exerciseID: "custom_weg", sets: 3, low: 8, high: 12, rest: 60), PlannedExercise(exerciseID: real.id, sets: 3, low: 8, high: 12, rest: 60)]
        app.start(PlannedSession(name: "Rest", focus: [], exercises: exercises, minutes: 20), planID: nil)
        XCTAssertEqual(app.active?.log.exercises.map(\.exerciseID), [real.id])
        XCTAssertNotNil(app.active?.currentExercise)
    }

    func testSwapKeepsFinishedSetsAndTeachesPreference() async throws {
        let app = try makeModel()
        app.prepareForTests()
        app.start(try XCTUnwrap(app.nextSession), planID: app.activePlan?.id)
        let workout = try XCTUnwrap(app.active)
        workout.go(to: 0)
        let old = try XCTUnwrap(workout.currentExercise)
        let count = workout.log.exercises.count
        let first = try XCTUnwrap(workout.openSet)
        workout.edit(first.id) { $0.weight = 30 }
        workout.complete(first.id)
        let other = try XCTUnwrap(app.library.alternatives(for: old, profile: app.profile).first)
        workout.swap(to: other)
        XCTAssertEqual(workout.log.exercises.count, count + 1)
        XCTAssertEqual(workout.currentExercise?.id, other.id)
        XCTAssertEqual(workout.log.exercises[0].sets.count, 1)
        workout.finishCurrentExercise()
        app.finish(workout.finished(effort: nil, note: nil, end: Date()))
        XCTAssertEqual(app.coach.exercises[old.id]?.swapped, 1)
    }

    func testWorkoutSurvivesRestart() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("restart-\(UUID().uuidString).sqlite")
        let app = try makeModel(at: file)
        app.prepareForTests()
        app.start(try XCTUnwrap(app.nextSession), planID: app.activePlan?.id)
        let set = try XCTUnwrap({ app.active?.go(to: 0); return app.active?.openSet }())
        app.active?.edit(set.id) { $0.weight = 42.5 }
        app.active?.complete(set.id)
        app.active?.stopTimers()

        let restarted = try makeModel(at: file)
        let resumed = try XCTUnwrap(restarted.active)
        XCTAssertEqual(resumed.doneSets, 1)
        XCTAssertEqual(resumed.logged(set.id)?.weight, 42.5)
        restarted.discard(resumed.log)
        XCTAssertNil(try makeModel(at: file).active)
    }

    func testListEditsKeepPosition() async throws {
        let app = try makeModel()
        app.prepareForTests()
        app.start(try XCTUnwrap(app.nextSession), planID: nil)
        let workout = try XCTUnwrap(app.active)
        workout.go(to: 1)
        let shown = workout.current?.id
        workout.removeExercise(at: 0)
        XCTAssertEqual(workout.current?.id, shown)
        workout.move(from: IndexSet(integer: 0), to: 2)
        XCTAssertEqual(workout.current?.id, shown)
        workout.add(app.library.all[0])
        XCTAssertEqual(workout.current?.id, shown)
        workout.addSet()
        XCTAssertEqual(workout.current?.sets.last?.isDone, false)
    }
}

#if os(iOS)
import ActivityKit

/// Startet eine echte Live-Aktivität. Das geht nur in der App auf dem Simulator oder iPhone.
@MainActor
final class LiveActivityTests: XCTestCase {
    func testActivityFollowsTheWorkout() async throws {
        try XCTSkipUnless(ActivityAuthorizationInfo().areActivitiesEnabled, "Live-Aktivitäten sind hier abgeschaltet")
        let controller = WorkoutActivityController()
        var state = WorkoutActivityAttributes.ContentState(exercise: "Kniebeuge", detail: "60 kg × 8", doneSets: 1, totalSets: 12)
        controller.start(title: "Ganzkörper A", startedAt: Date(), state: state)
        let activity = try XCTUnwrap(controller.activity, "iOS nimmt die Live-Aktivität nicht an")
        state.doneSets = 2
        controller.update(state)
        for _ in 0 ..< 50 where activity.content.state.doneSets != 2 { try await Task.sleep(for: .milliseconds(200)) }
        XCTAssertEqual(activity.content.state.doneSets, 2)
        controller.end()
        XCTAssertFalse(controller.isRunning)
        for _ in 0 ..< 50 where activity.activityState == .active { try await Task.sleep(for: .milliseconds(200)) }
        XCTAssertNotEqual(activity.activityState, .active)
    }
}
#endif
