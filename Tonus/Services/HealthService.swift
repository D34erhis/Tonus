import Foundation
import HealthKit
import Observation
import OSLog
import TonusCore

/// Aktivitätsdaten eines Tages aus Apple Health. nil heißt: keine Daten oder keine Freigabe.
struct ActivityDay: Identifiable, Equatable {
    let day: DayKey
    var steps: Double?
    /// Meter
    var walking: Double?
    var running: Double?
    var exerciseMinutes: Double?
    var activeEnergy: Double?
    var sleepHours: Double?
    var restingHeartRate: Double?
    var id: Int { day.value }
}

/// Liest Aktivität und Schlaf, schreibt auf Wunsch Trainings. Alles bleibt auf dem Gerät.
@MainActor
@Observable
final class HealthService {
    /// Herkunft der gezeigten Werte.
    enum Source { case none, health, sensor }

    private(set) var days: [ActivityDay] = []
    private(set) var source = Source.none
    private(set) var isLoading = false
    private(set) var lastError: String?

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private let log = Logger(subsystem: "de.tonus.app", category: "health")

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var today: ActivityDay? { days.last { $0.day == .today() } }

    private var readTypes: Set<HKObjectType> {
        [HKQuantityType(.stepCount), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.appleExerciseTime), HKQuantityType(.activeEnergyBurned),
         HKQuantityType(.heartRate), HKQuantityType(.restingHeartRate), HKCategoryType(.sleepAnalysis), HKObjectType.workoutType()]
    }

    /// Fragt die Freigabe an. iOS verrät nicht, ob Lesen erlaubt wurde; fehlende Daten werden als „–“ gezeigt.
    func connect(writing: Bool) async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: writing ? [HKObjectType.workoutType()] : [], read: readTypes)
            await refresh()
            return true
        } catch {
            log.error("Freigabe fehlgeschlagen: \(error.localizedDescription, privacy: .public)")
            lastError = error.localizedDescription
            return false
        }
    }

    /// Ersatz ohne Apple Health: Schritte und Strecke der letzten 7 Tage vom Bewegungssensor.
    func connectSensor() async -> Bool {
        let found = await StepSensor.days()
        guard !found.isEmpty else { return false }
        days = found
        source = .sensor
        return true
    }

    func reset() { days = []; source = .none }

    /// Nur in Entwicklungsversionen wahr: feste Beispielwerte für die Oberflächentests.
    private var usesSample = false
    #if DEBUG
    func useSample(_ sample: [ActivityDay]) {
        days = sample
        source = .health
        usesSample = true
    }
    #endif

    /// Lädt die letzten `count` Tage aus Apple Health.
    func refresh(days count: Int = 14) async {
        guard isAvailable, !isLoading, !usesSample else { return }
        isLoading = true
        defer { isLoading = false }
        let end = DayKey.today(), start = end.adding(days: -(count - 1))
        async let steps = sums(.stepCount, unit: .count(), from: start, to: end)
        async let distance = sums(.distanceWalkingRunning, unit: .meter(), from: start, to: end)
        async let minutes = sums(.appleExerciseTime, unit: .minute(), from: start, to: end)
        async let energy = sums(.activeEnergyBurned, unit: .kilocalorie(), from: start, to: end)
        async let heart = averages(.restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()), from: start, to: end)
        async let sleep = sleepHours(from: start, to: end)
        async let runs = runningDistance(from: start, to: end)
        let (s, d, m, e, h, z, r) = await (steps, distance, minutes, energy, heart, sleep, runs)
        source = .health
        days = DayKey.range(from: start, to: end).map { day in
            let run = r[day]
            return ActivityDay(day: day, steps: s[day], walking: d[day].map { max(0, $0 - (run ?? 0)) }, running: run, exerciseMinutes: m[day], activeEnergy: e[day], sleepHours: z[day], restingHeartRate: h[day])
        }
    }

    // MARK: Abfragen

    private func interval(_ start: DayKey, _ end: DayKey) -> (Date, Date) {
        let calendar = Calendar.tonus
        return (calendar.startOfDay(for: start.date()), calendar.startOfDay(for: end.adding(days: 1).date()))
    }

    private func collection(_ id: HKQuantityTypeIdentifier, options: HKStatisticsOptions, from start: DayKey, to end: DayKey) async -> HKStatisticsCollection? {
        let (from, to) = interval(start, end)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: from, end: to)),
            options: options, anchorDate: from, intervalComponents: DateComponents(day: 1))
        do { return try await descriptor.result(for: store) } catch {
            log.info("Keine Daten für \(id.rawValue, privacy: .public)")
            return nil
        }
    }

    private func sums(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from start: DayKey, to end: DayKey) async -> [DayKey: Double] {
        guard let result = await collection(id, options: .cumulativeSum, from: start, to: end) else { return [:] }
        return Dictionary(result.statistics().compactMap { item in item.sumQuantity().map { (DayKey(item.startDate), $0.doubleValue(for: unit)) } }, uniquingKeysWith: +)
    }

    private func averages(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from start: DayKey, to end: DayKey) async -> [DayKey: Double] {
        guard let result = await collection(id, options: .discreteAverage, from: start, to: end) else { return [:] }
        return Dictionary(result.statistics().compactMap { item in item.averageQuantity().map { (DayKey(item.startDate), $0.doubleValue(for: unit)) } }, uniquingKeysWith: { a, _ in a })
    }

    /// Schlaf wird dem Tag des Aufwachens zugeordnet. Überlappende Quellen (Uhr und iPhone) zählen nur einmal.
    private func sleepHours(from start: DayKey, to end: DayKey) async -> [DayKey: Double] {
        let (from, to) = interval(start, end)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: HKQuery.predicateForSamples(withStart: from.addingTimeInterval(-43_200), end: to))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        guard let samples = try? await descriptor.result(for: store) else { return [:] }
        let asleep: Set<Int> = [HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, HKCategoryValueSleepAnalysis.asleepCore.rawValue, HKCategoryValueSleepAnalysis.asleepDeep.rawValue, HKCategoryValueSleepAnalysis.asleepREM.rawValue]
        var result: [DayKey: Double] = [:]
        var current: (start: Date, end: Date)?
        func close() {
            guard let span = current else { return }
            // Bis 18 Uhr zählt der Schlaf zum selben Tag, danach zum nächsten.
            result[DayKey(span.end.addingTimeInterval(21_600)), default: 0] += span.end.timeIntervalSince(span.start) / 3600
        }
        for sample in samples where asleep.contains(sample.value) {
            if let span = current, sample.startDate <= span.end { current = (span.start, max(span.end, sample.endDate)) } else { close(); current = (sample.startDate, sample.endDate) }
        }
        close()
        return result
    }

    private func runningDistance(from start: DayKey, to end: DayKey) async -> [DayKey: Double] {
        let (from, to) = interval(start, end)
        let filter = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForSamples(withStart: from, end: to), HKQuery.predicateForWorkouts(with: .running)])
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(filter)], sortDescriptors: [SortDescriptor(\.startDate)])
        guard let runs = try? await descriptor.result(for: store) else { return [:] }
        var result: [DayKey: Double] = [:]
        for run in runs {
            guard let meters = run.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(for: .meter()) else { continue }
            result[DayKey(run.startDate), default: 0] += meters
        }
        return result
    }

    /// Durchschnittlicher Puls in einem Zeitraum, z. B. während des Trainings (mit Apple Watch).
    func heartRate(from start: Date, to end: Date) async -> Double? {
        guard isAvailable, !usesSample else { return nil }
        let descriptor = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.heartRate), predicate: HKQuery.predicateForSamples(withStart: start, end: end)), options: .discreteAverage)
        return try? await descriptor.result(for: store)?.averageQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
    }

    // MARK: Schreiben

    /// Speichert ein Training in Apple Health, ohne erfundene Kalorienangabe.
    func save(_ workout: WorkoutLog, library: ExerciseLibrary) async -> UUID? {
        guard isAvailable, let end = workout.endedAt, store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { return nil }
        let configuration = HKWorkoutConfiguration()
        let types = workout.exercises.compactMap { library[$0.exerciseID]?.type }
        configuration.activityType = types.allSatisfy { $0 == .mobility } ? .flexibility : (types.allSatisfy { $0 == .cardio || $0 == .conditioning } ? .mixedCardio : .traditionalStrengthTraining)
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: workout.startedAt)
            try await builder.addMetadata([HKMetadataKeyWorkoutBrandName: workout.title])
            try await builder.endCollection(at: end)
            return try await builder.finishWorkout()?.uuid
        } catch {
            log.error("Training nicht gespeichert: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
