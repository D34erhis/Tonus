@_exported import Foundation
public class HKObjectType: NSObject, @unchecked Sendable { public static func workoutType() -> HKWorkoutType { fatalError() } }
public class HKSampleType: HKObjectType, @unchecked Sendable {}
public class HKWorkoutType: HKSampleType, @unchecked Sendable {}
public struct HKQuantityTypeIdentifier: RawRepresentable, Hashable, Sendable {
    public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }
    public static let stepCount = HKQuantityTypeIdentifier(rawValue: ""), distanceWalkingRunning = stepCount, appleExerciseTime = stepCount, activeEnergyBurned = stepCount, heartRate = stepCount, restingHeartRate = stepCount
}
public struct HKCategoryTypeIdentifier: RawRepresentable, Hashable, Sendable { public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }; public static let sleepAnalysis = HKCategoryTypeIdentifier(rawValue: "") }
public class HKQuantityType: HKSampleType, @unchecked Sendable { public init(_ id: HKQuantityTypeIdentifier) {} }
public class HKCategoryType: HKSampleType, @unchecked Sendable { public init(_ id: HKCategoryTypeIdentifier) {} }
public class HKUnit: NSObject, @unchecked Sendable { public class func count() -> Self { fatalError() }; public class func meter() -> Self { fatalError() }; public class func minute() -> Self { fatalError() }; public class func kilocalorie() -> Self { fatalError() }; public func unitDivided(by unit: HKUnit) -> HKUnit { self } }
public class HKQuantity: NSObject, @unchecked Sendable { public func doubleValue(for unit: HKUnit) -> Double { 0 } }
public class HKObject: NSObject, @unchecked Sendable { public var uuid: UUID { UUID() } }
public class HKSample: HKObject, @unchecked Sendable { public var startDate: Date { Date() }; public var endDate: Date { Date() } }
public class HKQuantitySample: HKSample, @unchecked Sendable {}
public class HKCategorySample: HKSample, @unchecked Sendable { public var value: Int { 0 } }
public class HKWorkout: HKSample, @unchecked Sendable { public func statistics(for type: HKQuantityType) -> HKStatistics? { nil } }
public class HKStatistics: NSObject, @unchecked Sendable { public var startDate: Date { Date() }; public func sumQuantity() -> HKQuantity? { nil }; public func averageQuantity() -> HKQuantity? { nil } }
public class HKStatisticsCollection: NSObject, @unchecked Sendable { public func statistics() -> [HKStatistics] { [] } }
public struct HKStatisticsOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let cumulativeSum = HKStatisticsOptions(rawValue: 1), discreteAverage = HKStatisticsOptions(rawValue: 2) }
public enum HKCategoryValueSleepAnalysis: Int, Sendable { case inBed, asleepUnspecified, awake, asleepCore, asleepDeep, asleepREM }
public enum HKAuthorizationStatus: Int, Sendable { case notDetermined, sharingDenied, sharingAuthorized }
public enum HKWorkoutActivityType: UInt, Sendable { case running, flexibility, mixedCardio, traditionalStrengthTraining }
public struct HKQueryOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue } }
public class HKQuery: NSObject { public class func predicateForSamples(withStart start: Date?, end: Date?, options: HKQueryOptions = []) -> NSPredicate { fatalError() }; public class func predicateForWorkouts(with type: HKWorkoutActivityType) -> NSPredicate { fatalError() } }
public struct HKSamplePredicate<S: HKSample>: Sendable {}
extension HKSamplePredicate where S == HKQuantitySample { public static func quantitySample(type: HKQuantityType, predicate: NSPredicate? = nil) -> HKSamplePredicate<HKQuantitySample> { fatalError() } }
extension HKSamplePredicate where S == HKCategorySample { public static func categorySample(type: HKCategoryType, predicate: NSPredicate? = nil) -> HKSamplePredicate<HKCategorySample> { fatalError() } }
extension HKSamplePredicate where S == HKWorkout { public static func workout(_ predicate: NSPredicate? = nil) -> HKSamplePredicate<HKWorkout> { fatalError() } }
public struct HKStatisticsCollectionQueryDescriptor: Sendable { public init(predicate: HKSamplePredicate<HKQuantitySample>, options: HKStatisticsOptions, anchorDate: Date, intervalComponents: DateComponents) {}; public func result(for store: HKHealthStore) async throws -> HKStatisticsCollection { fatalError() } }
public struct HKStatisticsQueryDescriptor: Sendable { public init(predicate: HKSamplePredicate<HKQuantitySample>, options: HKStatisticsOptions) {}; public func result(for store: HKHealthStore) async throws -> HKStatistics? { nil } }
public struct HKSampleQueryDescriptor<S: HKSample>: Sendable { public init(predicates: [HKSamplePredicate<S>], sortDescriptors: [SortDescriptor<S>], limit: Int? = nil) {}; public func result(for store: HKHealthStore) async throws -> [S] { [] } }
public class HKDevice: NSObject, @unchecked Sendable { public class func local() -> HKDevice { fatalError() } }
public class HKWorkoutConfiguration: NSObject, @unchecked Sendable { public override init() {}; public var activityType: HKWorkoutActivityType = .running }
public class HKHealthStore: NSObject, @unchecked Sendable {
    public override init() {}
    public class func isHealthDataAvailable() -> Bool { false }
    public func authorizationStatus(for type: HKObjectType) -> HKAuthorizationStatus { .notDetermined }
    public func requestAuthorization(toShare typesToShare: Set<HKSampleType>, read typesToRead: Set<HKObjectType>) async throws {}
}
public class HKWorkoutBuilder: NSObject, @unchecked Sendable {
    public init(healthStore: HKHealthStore, configuration: HKWorkoutConfiguration, device: HKDevice?) {}
    public func beginCollection(at start: Date) async throws {}
    public func endCollection(at end: Date) async throws {}
    public func addMetadata(_ metadata: [String: Any]) async throws {}
    public func finishWorkout() async throws -> HKWorkout? { nil }
}
public let HKMetadataKeyWorkoutBrandName = ""
public let HKMetadataKeyIndoorWorkout = ""
