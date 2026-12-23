@_exported import Foundation
public struct UNAuthorizationOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let alert = UNAuthorizationOptions(rawValue: 1), sound = UNAuthorizationOptions(rawValue: 2), badge = UNAuthorizationOptions(rawValue: 4) }
public struct UNNotificationPresentationOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let sound = UNNotificationPresentationOptions(rawValue: 1), banner = UNNotificationPresentationOptions(rawValue: 2) }
public enum UNAuthorizationStatus: Int, Sendable { case notDetermined, denied, authorized, provisional, ephemeral }
public enum UNNotificationInterruptionLevel: UInt, Sendable { case passive, active, timeSensitive, critical }
public class UNNotificationSettings: NSObject, @unchecked Sendable { public var authorizationStatus: UNAuthorizationStatus { .denied } }
public class UNNotificationSound: NSObject { public class var `default`: UNNotificationSound { UNNotificationSound() } }
public class UNNotificationContent: NSObject, @unchecked Sendable {}
public class UNMutableNotificationContent: UNNotificationContent, @unchecked Sendable { public override init() {}; public var title = "", body = "", subtitle = ""; public var sound: UNNotificationSound?; public var interruptionLevel = UNNotificationInterruptionLevel.active }
public class UNNotificationTrigger: NSObject {}
public class UNTimeIntervalNotificationTrigger: UNNotificationTrigger { public init(timeInterval: TimeInterval, repeats: Bool) {} }
public class UNCalendarNotificationTrigger: UNNotificationTrigger { public init(dateMatching: DateComponents, repeats: Bool) {} }
public class UNNotificationRequest: NSObject, @unchecked Sendable { public init(identifier: String, content: UNNotificationContent, trigger: UNNotificationTrigger?) {} }
public class UNNotification: NSObject, @unchecked Sendable {}
@preconcurrency public protocol UNUserNotificationCenterDelegate: NSObjectProtocol { func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions }
public class UNUserNotificationCenter: NSObject, @unchecked Sendable {
    static let shared = UNUserNotificationCenter()
    public class func current() -> UNUserNotificationCenter { shared }
    public weak var delegate: (any UNUserNotificationCenterDelegate)?
    public func requestAuthorization(options: UNAuthorizationOptions = []) async throws -> Bool { false }
    public func notificationSettings() async -> UNNotificationSettings { UNNotificationSettings() }
    public func add(_ request: UNNotificationRequest, withCompletionHandler completionHandler: (@Sendable ((any Error)?) -> Void)? = nil) {}
    public func removePendingNotificationRequests(withIdentifiers: [String]) {}
    public func removeDeliveredNotifications(withIdentifiers: [String]) {}
    public func removeAllPendingNotificationRequests() {}
    public func removeAllDeliveredNotifications() {}
}
