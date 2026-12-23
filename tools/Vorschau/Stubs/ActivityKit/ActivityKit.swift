@_exported import Foundation
public protocol ActivityAttributes: Decodable, Encodable { associatedtype ContentState: Decodable, Encodable, Hashable }
public struct ActivityContent<State: Decodable & Encodable & Hashable>: @unchecked Sendable { public init(state: State, staleDate: Date?, relevanceScore: Double = 0) {}; public var state: State { fatalError() } }
public struct ActivityUIDismissalPolicy: Sendable { public static let immediate = ActivityUIDismissalPolicy(), `default` = ActivityUIDismissalPolicy() }
public struct PushType: Sendable { public static let token = PushType() }
public class Activity<Attributes: ActivityAttributes>: Identifiable, @unchecked Sendable {
    public static func request(attributes: Attributes, content: ActivityContent<Attributes.ContentState>, pushType: PushType? = nil) throws -> Activity<Attributes> { fatalError() }
    public static var activities: [Activity<Attributes>] { [] }
    public func update(_ content: ActivityContent<Attributes.ContentState>) async {}
    public func end(_ content: ActivityContent<Attributes.ContentState>?, dismissalPolicy: ActivityUIDismissalPolicy = .default) async {}
}
public class ActivityAuthorizationInfo { public init() {}; public var areActivitiesEnabled: Bool { false } }
