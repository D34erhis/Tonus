@_exported import Foundation
public enum CMAuthorizationStatus: Int, Sendable { case notDetermined, restricted, denied, authorized }
public class CMPedometerData: NSObject, @unchecked Sendable { public var numberOfSteps: NSNumber { 0 }; public var distance: NSNumber? { nil } }
public class CMPedometer: NSObject {
    public override init() {}
    public class func isStepCountingAvailable() -> Bool { false }
    public class func authorizationStatus() -> CMAuthorizationStatus { .denied }
    public func queryPedometerData(from start: Date, to end: Date, withHandler handler: @escaping @Sendable (CMPedometerData?, (any Error)?) -> Void) {}
}
