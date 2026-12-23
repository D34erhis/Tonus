import XCTest
@testable import TonusCore

final class PlanGeneratorTests: XCTestCase {
    let generator = PlanGenerator(library: library, settings: AppSettings())

    /// Viele Kombinationen: Jeder Plan muss Ausrüstung, Alter, Zeit und Einschränkungen einhalten.
    func testEveryCombinationIsValid() {
        let gear: [Set<Equipment>] = [[], [.band], [.dumbbell], Equipment.homeBasics, [.dumbbell, .bench, .pullUpBar], [.barbell, .rack, .bench], Equipment.gym]
        var checked = 0
        for age in [nil, 12, 15, 17, 25, 68] as [Int?] {
            for level in TrainingLevel.allCases {
                for (g, equipment) in gear.enumerated() {
                    for days in [1, 3, 4, 6] {
                        let minutes = [15, 30, 45, 75][(days + g) % 4]
                        let limits: Set<Joint> = (days + g) % 3 == 0 ? [.knee, .shoulder] : []
                        let profile = makeProfile(age: age, level: level, days: days, minutes: minutes, equipment: equipment, styles: g % 2 == 0 ? [.muscle] : [.strength], limits: limits)
                        for split in [SplitKind.automatic, .pushPullLegs] {
                            let plan = generator.makePlan(PlanRequest(profile: profile, split: split))
                            checked += 1
                            let rules = TrainingRules(profile)
                            XCTAssertEqual(plan.weekdays.count, days)
                            XCTAssertFalse(plan.sessions.isEmpty)
                            for session in plan.sessions {
                                let label = "\(String(describing: age)) \(level) g\(g) d\(days) \(split) \(session.name)"
                                XCTAssertFalse(session.exercises.isEmpty, label)
                                XCTAssertLessThanOrEqual(Double(session.minutes), Double(min(minutes, rules.maxMinutes)) * 1.25 + 4, label)
                                XCTAssertEqual(Set(session.exercises.map(\.exerciseID)).count, session.exercises.count, label)
                                for planned in session.exercises + session.warmup {
                                    let e = library[planned.exerciseID]!
                                    XCTAssertTrue(e.isAvailable(with: equipment), "\(label): \(e.id)")
                                    XCTAssertTrue(limits.allSatisfy { e.stressLevel($0) < 2 }, "\(label): \(e.id)")
                                    XCTAssertLessThanOrEqual(planned.sets, rules.maxSetsPerExercise, "\(label): \(e.id)")
                                    XCTAssertLessThanOrEqual(planned.low, planned.high)
                                    if profile.isMinor {
                                        XCTAssertNotEqual(e.youth, .later, e.id)
                                        if e.tracking == .weightReps { XCTAssertGreaterThanOrEqual(planned.low, 8, e.id); XCTAssertGreaterThanOrEqual(planned.reserve, 3) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(checked, 900)
    }

    func testMinorsAreLimitedAndGetReasons() {
        let plan = generator.makePlan(PlanRequest(profile: makeProfile(age: 15, level: .advanced, days: 6)))
        let strength = plan.sessions.filter { $0.name != SessionKind.recovery.name }
        XCTAssertLessThanOrEqual(strength.count, 4)
        XCTAssertEqual(plan.sessions.count, 6)
        XCTAssertTrue(plan.reasons.contains { $0.contains("Unter 18") })
    }

    func testWeeklyVolumeStaysInRange() {
        for level in TrainingLevel.allCases {
            let profile = makeProfile(level: level, days: 4)
            let plan = generator.makePlan(PlanRequest(profile: profile))
            let sets = SessionBuilder.weeklySets(plan.sessions, library: library, perWeek: 1)
            for (muscle, value) in sets { XCTAssertLessThanOrEqual(value, Double(TrainingRules(profile).weeklySets(for: muscle).upperBound) + 2, "\(level) \(muscle)") }
            XCTAssertGreaterThanOrEqual(sets[.quads, default: 0], 6)
            XCTAssertGreaterThanOrEqual(sets[.upperBack, default: 0] + sets[.lats, default: 0], 8)
        }
    }

    func testFocusRaisesVolumeAndSeedChangesSelection() {
        let profile = makeProfile(days: 4)
        let normal = SessionBuilder.weeklySets(generator.makePlan(PlanRequest(profile: profile)).sessions, library: library, perWeek: 1)
        let focused = SessionBuilder.weeklySets(generator.makePlan(PlanRequest(profile: profile, muscles: [.biceps])).sessions, library: library, perWeek: 1)
        XCTAssertGreaterThan(focused[.biceps, default: 0], normal[.biceps, default: 0])
        let ids = { (seed: UInt64) in self.generator.makePlan(PlanRequest(profile: profile, seed: seed)).sessions.flatMap { $0.exercises.map(\.exerciseID) } }
        XCTAssertEqual(ids(3), ids(3))
        XCTAssertNotEqual(ids(1), ids(2))
    }

    func testCustomSelectionCoversMusclesAndAddsCounterparts() {
        let profile = makeProfile(days: 3)
        let plan = generator.makePlan(PlanRequest(profile: profile, split: .custom, muscles: [.chestMid, .triceps]))
        let primaries = Set(plan.sessions.flatMap(\.exercises).flatMap { library[$0.exerciseID]!.primary })
        XCTAssertTrue(primaries.isSuperset(of: [.chestMid, .triceps]))
        XCTAssertTrue(primaries.contains(.upperBack))
        var settings = AppSettings(); settings.balancesPlan = false
        let plain = PlanGenerator(library: library, settings: settings).makePlan(PlanRequest(profile: profile, split: .custom, muscles: [.chestMid, .triceps]))
        XCTAssertFalse(plain.sessions.flatMap(\.exercises).contains { library[$0.exerciseID]!.primary.contains(.upperBack) })
        for muscle in Muscle.allCases {
            let (session, _) = generator.makeSession(muscles: [muscle], profile: profile, minutes: 30)
            XCTAssertTrue(session.exercises.contains { library[$0.exerciseID]!.allMuscles.contains(muscle) }, muscle.rawValue)
        }
    }

    /// Jede Muskelauswahl ergibt mit jeder Ausrüstung eine sinnvolle Einheit oder ehrlich gar keine.
    func testChosenMusclesFillTheSession() {
        let selections = MuscleGroup.allCases.map { Set($0.muscles) } + Muscle.allCases.map { [$0] }
        for (equipment, name) in [(Set<Equipment>(), "ohne"), (Equipment.homeBasics, "zuhause"), (Equipment.gym, "studio")] {
            for level in [TrainingLevel.beginner, .advanced] {
                for muscles in selections {
                    for minutes in [30, 60] {
                        var profile = UserProfile(); profile.equipment = equipment; profile.level = level
                        let (session, reasons) = generator.makeSession(muscles: muscles, profile: profile, minutes: minutes, seed: 3)
                        let label = "\(name), \(level), \([Muscle](muscles).summary), \(minutes) Minuten"
                        let exercises = session.exercises.compactMap { library[$0.exerciseID] }
                        let wanted = Set(muscles.map(TrainingVolume.merged))
                        if exercises.isEmpty {
                            XCTAssertTrue(equipment.isEmpty, "Leer trotz Geräten: \(label)")
                            XCTAssertEqual(session.minutes, 0, label)
                            XCTAssertFalse(library.all.contains { exercise in
                                ![.mobility, .cardio, .plyo].contains(exercise.type) && exercise.difficulty <= TrainingRules(profile).maxDifficulty && Suitability.isAllowed(exercise, for: profile) && !wanted.isDisjoint(with: exercise.allMuscles.map(TrainingVolume.merged))
                            }, "Leer, obwohl es Übungen gibt: \(label)")
                            continue
                        }
                        XCTAssertFalse(wanted.isDisjoint(with: exercises.flatMap(\.allMuscles).map(TrainingVolume.merged)), "Auswahl nicht trainiert: \(label)")
                        XCTAssertEqual(Set(exercises.map(\.id)).count, exercises.count, "Übung doppelt: \(label)")
                        XCTAssertLessThanOrEqual(Double(session.minutes), Double(minutes) * 1.15, "Zu lang: \(label)")
                        if Double(session.minutes) < Double(minutes) * 0.75 { XCTAssertFalse(reasons.isEmpty, "Kürzer ohne Hinweis: \(label)") }
                        let volume = TrainingVolume.sets(zip(exercises, session.exercises).map { ($0, Double($1.sets)) })
                        for (muscle, sets) in volume { XCTAssertLessThanOrEqual(sets, Double(TrainingRules(profile).weeklySets(for: muscle).upperBound) + 1, "\(muscle) in einer Einheit überlastet: \(label)") }
                    }
                }
            }
        }
        var profile = UserProfile(); profile.equipment = []; profile.level = .beginner
        let shoulders = generator.makeSession(muscles: Set(MuscleGroup.shoulders.muscles), profile: profile, minutes: 30).session
        XCTAssertGreaterThanOrEqual(shoulders.minutes, 22)
        XCTAssertGreaterThanOrEqual(shoulders.exercises.count, 4)
    }

    /// Wer erst kurz trainiert, bekommt trotz höherem Level einen passenden Einstieg und erfährt den Grund.
    func testTrainingTimeLimitsTheLevel() {
        var profile = makeProfile(age: 30, level: .advanced, days: 4, minutes: 60, equipment: Equipment.gym)
        XCTAssertEqual(profile.planningLevel, .advanced)
        let full = generator.makePlan(PlanRequest(profile: profile))
        profile.experienceMonths = 0
        XCTAssertEqual(profile.planningLevel, .beginner)
        let start = generator.makePlan(PlanRequest(profile: profile))
        XCTAssertLessThan(start.sessions.reduce(0) { $0 + $1.totalSets }, full.sessions.reduce(0) { $0 + $1.totalSets })
        XCTAssertTrue(start.sessions.flatMap(\.exercises).allSatisfy { library[$0.exerciseID]!.difficulty == .beginner })
        XCTAssertTrue(start.reasons.contains { $0.contains("noch nicht lange") })
        XCTAssertFalse(full.reasons.contains { $0.contains("noch nicht lange") })
        // Der angenommene Vorschlag des Coaches hebt beides an.
        profile.raise(to: .intermediate)
        XCTAssertEqual(profile.planningLevel, .intermediate)
        XCTAssertEqual(profile.level, .advanced)
        profile.raise(to: .advanced)
        XCTAssertEqual(profile.planningLevel, .advanced)
        profile.level = .beginner; profile.experienceMonths = 60
        XCTAssertEqual(profile.planningLevel, .beginner, "Lange Erfahrung hebt das gewählte Level nicht an")
    }

    /// „Beweglichkeit“ bringt Dehnübungen ans Ende jeder Krafteinheit und als einziger Wunsch eigene Einheiten.
    func testMobilityStyleAddsStretching() {
        for equipment in [Set<Equipment>(), Equipment.gym] {
            for minutes in [30, 60] {
                let profile = makeProfile(days: 3, minutes: minutes, equipment: equipment, styles: [.muscle, .mobility])
                let plan = generator.makePlan(PlanRequest(profile: profile))
                XCTAssertTrue(plan.reasons.contains { $0.contains("dehnst") })
                for session in plan.sessions {
                    let exercises = session.exercises.map { library[$0.exerciseID]! }
                    let end = exercises.suffix(minutes >= 40 ? 3 : 2)
                    XCTAssertTrue(end.allSatisfy { $0.type == .mobility && $0.tracking == .duration }, "\(session.name): \(exercises.map(\.name))")
                    let trained = Set(exercises.filter { $0.type != .mobility }.flatMap(\.allMuscles).map(TrainingVolume.merged))
                    XCTAssertTrue(end.allSatisfy { !trained.isDisjoint(with: $0.primary) })
                    XCTAssertTrue(session.exercises.filter { library[$0.exerciseID]!.type == .mobility }.allSatisfy { $0.sets == 1 })
                    XCTAssertLessThanOrEqual(Double(session.minutes), Double(minutes) * 1.15)
                }
            }
        }
        let plan = generator.makePlan(PlanRequest(profile: makeProfile(days: 4, minutes: 45, styles: [.mobility])))
        XCTAssertEqual(plan.sessions.count, 4)
        XCTAssertEqual(plan.sessions.filter { $0.name == SessionKind.recovery.name }.count, 2)
        let single = generator.makeSession(muscles: [.quads, .glutes], profile: makeProfile(styles: [.muscle, .mobility]), minutes: 45).session
        XCTAssertEqual(library[single.exercises.last!.exerciseID]!.type, .mobility)
    }

    func testBodyHeightShapesEquipmentAndSetup() {
        func machines(_ height: Double?) -> (count: Int, reasons: [String]) {
            var profile = makeProfile(age: 30, level: .intermediate, days: 3, minutes: 60, equipment: Equipment.gym)
            profile.heightCm = height
            let plans = (1 ... 6).map { generator.makePlan(PlanRequest(profile: profile, seed: $0)) }
            return (plans.flatMap(\.sessions).flatMap(\.exercises).filter { library[$0.exerciseID]!.allEquipment.contains(.machine) }.count, plans[0].reasons)
        }
        let usual = machines(178), small = machines(150)
        XCTAssertEqual(usual.count, machines(nil).count)
        XCTAssertLessThan(small.count, usual.count)
        XCTAssertTrue(small.reasons.contains { $0.contains("Maschinen") })
        XCTAssertFalse(usual.reasons.contains { $0.contains("Maschinen") })

        var profile = UserProfile()
        XCTAssertNil(BodySizeAdvice.setup(for: library["step_up"]!, profile: profile))
        profile.heightCm = 180
        XCTAssertTrue(BodySizeAdvice.setup(for: library["step_up"]!, profile: profile)!.contains("50 cm"))
        XCTAssertTrue(BodySizeAdvice.setup(for: library["squat_box"]!, profile: profile)!.contains("50 cm"))
        XCTAssertNil(BodySizeAdvice.setup(for: library["push_up"]!, profile: profile))
        for id in ["step_up_dumbbell", "split_squat_bulgarian", "squat_single_leg"] { XCTAssertNotNil(library[id], id) }
        profile.heightCm = 17
        XCTAssertNil(BodySizeAdvice.setup(for: library["step_up"]!, profile: profile), "Tippfehler dürfen keine Empfehlung ergeben")
    }

    func testAvoidedAndPainfulExercisesDisappear() {
        var profile = makeProfile(days: 3)
        let first = generator.makePlan(PlanRequest(profile: profile)).sessions[0].exercises[0].exerciseID
        profile.avoidedExercises = [first]
        XCTAssertFalse(generator.makePlan(PlanRequest(profile: profile)).sessions.flatMap(\.exercises).contains { $0.exerciseID == first })
        profile.avoidedExercises = []
        var log = makeWorkout(3, [(first, [(20, 10, 2)])]); log.exercises[0].discomfort = true
        let model = CoachModel(workouts: [log], library: library, profile: profile)
        let next = PlanGenerator(library: library, settings: AppSettings(), model: model).makePlan(PlanRequest(profile: profile))
        XCTAssertFalse(next.sessions.flatMap(\.exercises).contains { $0.exerciseID == first })
    }

    func testRotationContinuesAfterMissedDays() {
        let plan = generator.makePlan(PlanRequest(profile: makeProfile(days: 3)))
        XCTAssertEqual(plan.nextSession(after: [])?.id, plan.sessions[0].id)
        let log = makeWorkout(9, [("push_up", [(nil, 10, 2)])], planID: plan.id, sessionID: plan.sessions[0].id)
        XCTAssertEqual(plan.nextSession(after: [log])?.id, plan.sessions[1].id)
        let last = makeWorkout(1, [("push_up", [(nil, 10, 2)])], planID: plan.id, sessionID: plan.sessions[2].id)
        XCTAssertEqual(plan.nextSession(after: [log, last])?.id, plan.sessions[0].id)
        let monday = DayKey(value: 20261221)
        XCTAssertEqual(plan.nextTrainingDay(from: monday, trainedToday: false), monday)
        XCTAssertEqual(plan.nextTrainingDay(from: monday, trainedToday: true), DayKey(value: 20261223))
    }
}

final class CoachModelTests: XCTestCase {
    func testLearnsProgressAndTrend() {
        let logs = (0 ..< 8).map { i in makeWorkout(56 - i * 7, [("bench_press_barbell", [(60 + Double(i) * 2.5, 8, 2), (60 + Double(i) * 2.5, 8, 2)])]) }
        let model = CoachModel(workouts: logs, library: library, profile: makeProfile())
        let state = model.exercises["bench_press_barbell"]!
        XCTAssertEqual(state.sessions, 8)
        XCTAssertEqual(state.capacity, 77.5 * (1 + 10.0 / 30), accuracy: 6)
        XCTAssertGreaterThan(state.weeklyTrend ?? 0, 0.01)
        XCTAssertLessThan(state.uncertainty, 0.05)
    }

    func testRecoveryFadesAndIsOnlyCategorical() {
        let model = CoachModel(workouts: [makeWorkout(0, [("squat_back_barbell", Array(repeating: (80, 8, 1), count: 5))])], library: library, profile: makeProfile())
        let end = DayKey.today().at(hour: 18)
        XCTAssertEqual(model.recovery(of: .quads, at: end), .loaded)
        XCTAssertEqual(model.recovery(of: .biceps, at: end), .fresh)
        XCTAssertEqual(model.recovery(of: .quads, at: end.addingTimeInterval(4 * 86_400)), .fresh)
        let days = model.daysUntilFresh(.quads, at: end)!
        XCTAssertLessThan(days.lowerBound, days.upperBound)
    }

    func testRecoveryTimeAdaptsToThePerson() {
        // Immer am Folgetag deutlich schwächer: Der Muskel braucht offenbar länger.
        var slow: [WorkoutLog] = [], fast: [WorkoutLog] = []
        for i in 0 ..< 10 {
            let day = 60 - i * 6
            let hard: (String, [(Double?, Int, Int?)]) = ("leg_press", Array(repeating: (100, 10, 1), count: 5))
            slow += [makeWorkout(day, [hard]), makeWorkout(day - 1, [("leg_press", Array(repeating: (80, 8, 1), count: 4))])]
            fast += [makeWorkout(day, [hard]), makeWorkout(day - 1, [("leg_press", Array(repeating: (110, 11, 1), count: 4))])]
        }
        let a = CoachModel(workouts: slow, library: library, profile: makeProfile()), b = CoachModel(workouts: fast, library: library, profile: makeProfile())
        XCTAssertGreaterThan(a.halfLife(.quads), b.halfLife(.quads))
    }

    func testLoadAdviceFollowsDoubleProgression() {
        let advisor = LoadAdvisor(profile: makeProfile(), settings: AppSettings())
        let bench = library["bench_press_barbell"]!
        let target = PlannedExercise(exerciseID: bench.id, sets: 3, low: 6, high: 10, rest: 120)
        func advice(_ logs: [WorkoutLog], readiness: ReadinessLevel = .normal, profile: UserProfile = makeProfile()) -> LoadAdvice {
            LoadAdvisor(profile: profile, settings: AppSettings()).advice(for: bench, target: target, state: CoachModel(workouts: logs, library: library, profile: profile).exercises[bench.id], readiness: readiness)
        }
        XCTAssertEqual(advisor.advice(for: bench, target: target, state: nil).change, .first)
        XCTAssertNil(advisor.advice(for: bench, target: target, state: nil).weight)
        let top: [(Double?, Int, Int?)] = [(60, 10, 2), (60, 10, 2), (60, 10, 2)]
        XCTAssertEqual(advice([makeWorkout(3, [(bench.id, top)], target: 6 ... 10)]).weight, 62.5)
        XCTAssertEqual(advice([makeWorkout(3, [(bench.id, [(60, 9, 2), (60, 8, 2), (60, 7, 2)])], target: 6 ... 10)]).weight, 60)
        let below = makeWorkout(7, [(bench.id, [(60, 5, 0), (60, 4, 0), (60, 4, 0)])], target: 6 ... 10)
        let below2 = makeWorkout(3, [(bench.id, [(60, 5, 0), (60, 4, 0), (60, 4, 0)])], target: 6 ... 10)
        XCTAssertEqual(advice([below, below2]).change, .down)
        XCTAssertEqual(advice([makeWorkout(50, [(bench.id, top)], target: 6 ... 10)]).weight, 47.5)
        XCTAssertEqual(advice([makeWorkout(3, [(bench.id, top)], target: 6 ... 10)], readiness: .reduced).change, .down)
        // Jugendliche bestätigen das obere Ziel zweimal.
        let teen = makeProfile(age: 16)
        XCTAssertEqual(advice([makeWorkout(3, [(bench.id, top)], target: 6 ... 10)], profile: teen).change, .same)
        XCTAssertEqual(advice([makeWorkout(7, [(bench.id, top)], target: 6 ... 10), makeWorkout(3, [(bench.id, top)], target: 6 ... 10)], profile: teen).change, .up)
    }

    func testSmallDumbbellsCollectRepsBeforeBigJump() {
        let curl = library["curl_dumbbell"]!
        let target = PlannedExercise(exerciseID: curl.id, sets: 2, low: 8, high: 12, rest: 60)
        let model = CoachModel(workouts: [makeWorkout(3, [(curl.id, [(8, 12, 2), (8, 12, 2)])])], library: library, profile: makeProfile())
        let advice = LoadAdvisor(profile: makeProfile(), settings: AppSettings()).advice(for: curl, target: target, state: model.exercises[curl.id])
        XCTAssertEqual(advice.weight, 8)
        XCTAssertEqual(advice.high, 15)
    }

    /// Die nächste Stufe wird nur genannt, wenn sie mit der eigenen Ausrüstung möglich ist.
    func testBodyweightProgressNamesAPossibleNextStep() {
        func reason(_ id: String, equipment: Set<Equipment>, reps: Int) -> String {
            let exercise = library[id]!, profile = makeProfile(equipment: equipment)
            let target = PlannedExercise(exerciseID: id, sets: 2, low: reps - 5, high: reps, rest: 60)
            let logs = [7, 3].map { makeWorkout($0, [(id, [(nil, reps, 2), (nil, reps, 2)])], target: (reps - 5) ... reps) }
            let state = CoachModel(workouts: logs, library: library, profile: profile).exercises[id]
            return LoadAdvisor(profile: profile, settings: AppSettings(), library: library).advice(for: exercise, target: target, state: state).reason
        }
        XCTAssertTrue(reason("push_up_knee", equipment: [], reps: 15).contains("Liegestütz"))
        // Vom einbeinigen Beckenheben geht es mit Bank zum Hip Thrust, ohne Bank langsamer oder mit Zusatzgewicht.
        XCTAssertTrue(reason("glute_bridge_single", equipment: [.bench], reps: 15).contains("Hip Thrust"))
        XCTAssertTrue(reason("glute_bridge_single", equipment: [], reps: 15).contains("langsamer"))
    }

    func testWarmupAndPlates() {
        let advisor = LoadAdvisor(profile: makeProfile(), settings: AppSettings())
        let sets = advisor.warmupSets(for: library["squat_back_barbell"]!, workWeight: 100)
        XCTAssertEqual(sets.compactMap(\.weight), [45, 65, 82.5])
        XCTAssertTrue(advisor.warmupSets(for: library["curl_dumbbell"]!, workWeight: 10).isEmpty)
        XCTAssertEqual(PlateCalculator.perSide(total: 102.5, bar: 20, available: AppSettings().plates).plates, [25, 15, 1.25])
        XCTAssertEqual(PlateCalculator.perSide(total: 61, bar: 20, available: AppSettings().plates).rest, 1, accuracy: 0.001)
    }

    /// Auch selbst bearbeitete Pläne bleiben unter 18 ohne Maximalversuche.
    func testMinorsLimitsApplyToEditedPlans() {
        let bench = library["bench_press_barbell"]!, plank = library.all.first { $0.tracking == .duration }!
        let extreme = PlannedExercise(exerciseID: bench.id, sets: 10, low: 1, high: 2, rest: 60, reserve: 0)
        for age in [12, 15, 17] {
            let rules = TrainingRules(makeProfile(age: age, level: .advanced))
            let limited = rules.limited(extreme, for: bench)
            XCTAssertLessThanOrEqual(limited.sets, 3)
            XCTAssertGreaterThanOrEqual(limited.low, 8)
            XCTAssertGreaterThanOrEqual(limited.high, limited.low)
            XCTAssertGreaterThanOrEqual(limited.reserve, 3)
            XCTAssertEqual(rules.limited(limited, for: bench), limited)
        }
        XCTAssertEqual(TrainingRules(makeProfile(age: 17)).limited(PlannedExercise(exerciseID: plank.id, sets: 2, low: 5, high: 10, rest: 30), for: plank).low, 5, "Haltezeiten sind keine Wiederholungen")
        XCTAssertEqual(TrainingRules(makeProfile(age: 30)).limited(extreme, for: bench), extreme)
    }

    func testReadiness() {
        let model = CoachModel(workouts: [], library: library, profile: makeProfile())
        XCTAssertEqual(model.readiness(check: nil, sleepHours: nil, focus: []).level, .normal)
        XCTAssertLessThanOrEqual(model.readiness(check: ReadinessCheck(energy: 1, sleep: 1, freshness: 2), sleepHours: 4, focus: []).level, .low)
        XCTAssertEqual(model.readiness(check: ReadinessCheck(energy: 5, sleep: 5, freshness: 5), sleepHours: 8.5, focus: []).level, .high)
    }

    func testSuggestions() {
        let profile = makeProfile(days: 3)
        let generator = PlanGenerator(library: library, settings: AppSettings())
        var plan = generator.makePlan(PlanRequest(profile: profile))
        plan.sessions[0].exercises[0] = PlannedExercise(exerciseID: "push_up", sets: 3, low: 8, high: 12, rest: 90)
        func suggestions(_ logs: [WorkoutLog]) -> [CoachSuggestion] {
            PlanAdvisor(library: library, profile: profile, settings: AppSettings(), model: CoachModel(workouts: logs, library: library, profile: profile)).suggestions(plan: plan, workouts: logs)
        }
        let easy = [makeWorkout(6, [("push_up", [(nil, 12, 2), (nil, 12, 2)])]), makeWorkout(3, [("push_up", [(nil, 13, 2), (nil, 12, 2)])])]
        XCTAssertEqual(suggestions(easy).first { $0.id == "ready.push_up" }?.action, .swapExercise(from: "push_up", to: "push_up_decline"))
        let hard = [makeWorkout(6, [("push_up", [(nil, 4, 0)])], feedback: .tooHard), makeWorkout(3, [("push_up", [(nil, 4, 0)])], feedback: .tooHard)]
        XCTAssertEqual(suggestions(hard).first { $0.id == "hard.push_up" }?.action, .swapExercise(from: "push_up", to: "push_up_incline"))
        var pain = makeWorkout(2, [("push_up", [(nil, 8, 2)])]); pain.exercises[0].discomfort = true
        let first = suggestions([pain]).first!
        XCTAssertEqual(first.id, "pain.push_up")
        let advisor = PlanAdvisor(library: library, profile: profile, settings: AppSettings(), model: CoachModel(workouts: [pain], library: library, profile: profile))
        let changed = advisor.apply(first.action, to: plan, generator: generator)
        XCTAssertFalse(changed.sessions[0].exercises.contains { $0.exerciseID == "push_up" })
        XCTAssertLessThan(advisor.apply(.lighterWeek, to: plan, generator: generator).sessions[0].totalSets, plan.sessions[0].totalSets)
        XCTAssertEqual(advisor.apply(.fewerDays(2), to: plan, generator: generator).weekdays.count, 2)
    }

    func testWishParser() {
        let a = WishParser.parse("Heute nur 25 Minuten, nur Kurzhanteln, die Schulter zwickt")
        XCTAssertEqual(a.minutes, 25); XCTAssertEqual(a.equipment, [.dumbbell]); XCTAssertEqual(a.limitations, [.shoulder]); XCTAssertTrue(a.muscles.isEmpty)
        let b = WishParser.parse("Brust und Trizeps ohne Geräte, eine halbe Stunde")
        XCTAssertTrue(b.muscles.isSuperset(of: [.chestMid, .triceps])); XCTAssertEqual(b.equipment, []); XCTAssertEqual(b.minutes, 30)
        let c = WishParser.parse("Bin müde und habe Muskelkater in den Beinen")
        XCTAssertTrue(c.wantsLighter); XCTAssertTrue(c.excluded.contains(.quads)); XCTAssertTrue(c.muscles.isEmpty)
        let d = WishParser.parse("Rücken, 1 Stunde, richtig hart")
        XCTAssertEqual(d.muscles, [.lats, .upperBack]); XCTAssertEqual(d.minutes, 60); XCTAssertTrue(d.wantsHarder)
        let e = WishParser.parse("Mein Knie tut weh. Oberkörper, 45min")
        XCTAssertEqual(e.limitations, [.knee]); XCTAssertEqual(e.minutes, 45); XCTAssertTrue(e.muscles.contains(.chestMid))
        XCTAssertTrue(WishParser.parse("Hallo").isEmpty)
    }
}
