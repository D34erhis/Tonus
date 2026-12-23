@_exported import Foundation

public struct CGAffineTransform: Equatable, Sendable {
    public init(scaleX: CGFloat, y: CGFloat) {}
    public init(translationX: CGFloat, y: CGFloat) {}
    public static let identity = CGAffineTransform(scaleX: 1, y: 1)
}

public final class CGImage: @unchecked Sendable {
    public var width: Int { 0 }
    public var height: Int { 0 }
    public func cropping(to rect: CGRect) -> CGImage? { nil }
}

public final class CGColor {}
