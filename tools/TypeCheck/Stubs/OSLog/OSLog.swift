@_exported import Foundation
#if canImport(FoundationNetworking)
@_exported import FoundationNetworking
#endif
public struct OSLogPrivacy: Sendable { public static let `public` = OSLogPrivacy(), `private` = OSLogPrivacy(), auto = OSLogPrivacy() }
public struct OSLogInterpolation: StringInterpolationProtocol {
    public init(literalCapacity: Int, interpolationCount: Int) {}
    public mutating func appendLiteral(_ literal: String) {}
    public mutating func appendInterpolation(_ value: @autoclosure @escaping () -> String, privacy: OSLogPrivacy = .auto) {}
    public mutating func appendInterpolation(_ value: @autoclosure @escaping () -> Int, privacy: OSLogPrivacy = .auto) {}
}
public struct OSLogMessage: ExpressibleByStringInterpolation { public init(stringLiteral value: String) {}; public init(stringInterpolation: OSLogInterpolation) {} }
public struct Logger: Sendable { public init(subsystem: String, category: String) {}; public func error(_ message: OSLogMessage) {}; public func info(_ message: OSLogMessage) {}; public func debug(_ message: OSLogMessage) {}; public func notice(_ message: OSLogMessage) {} }
