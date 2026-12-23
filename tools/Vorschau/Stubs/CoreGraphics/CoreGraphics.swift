@_exported import Foundation

public struct CGAffineTransform: Equatable, Sendable {
    public var sx: CGFloat = 1, sy: CGFloat = 1, tx: CGFloat = 0, ty: CGFloat = 0
    public init(scaleX: CGFloat, y: CGFloat) { sx = scaleX; sy = y }
    public init(translationX: CGFloat, y: CGFloat) { tx = translationX; ty = y }
    public static let identity = CGAffineTransform(scaleX: 1, y: 1)
    public func apply(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * sx + tx, y: p.y * sy + ty) }
}

public final class CGImage: @unchecked Sendable {
    public var width: Int { 0 }
    public var height: Int { 0 }
    public func cropping(to rect: CGRect) -> CGImage? { nil }
}

public final class CGColor {}
