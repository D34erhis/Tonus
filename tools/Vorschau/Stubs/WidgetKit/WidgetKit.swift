@_exported import SwiftUI
import ActivityKit
@MainActor @preconcurrency public protocol WidgetConfiguration { associatedtype Body: WidgetConfiguration; var body: Body { get } }
extension Never: WidgetConfiguration {}
@MainActor @preconcurrency public protocol Widget { associatedtype Body: WidgetConfiguration; var body: Body { get }; init() }
extension Never: Widget { public init() { fatalError() } }
@resultBuilder public enum WidgetBundleBuilder { public static func buildBlock<W: Widget>(_ w: W) -> W { w } }
@MainActor @preconcurrency public protocol WidgetBundle { associatedtype Body: Widget; @WidgetBundleBuilder var body: Body { get }; init() }
extension WidgetBundle { public static func main() {} }
public struct ActivityViewContext<Attributes: ActivityAttributes> { public let state: Attributes.ContentState; public let attributes: Attributes; public var isStale: Bool { false } }
public struct DynamicIslandExpandedRegionPosition: Sendable { public static let leading = DynamicIslandExpandedRegionPosition(), trailing = DynamicIslandExpandedRegionPosition(), center = DynamicIslandExpandedRegionPosition(), bottom = DynamicIslandExpandedRegionPosition() }
public struct DynamicIslandExpandedRegion<Content: View> { public init(_ position: DynamicIslandExpandedRegionPosition, priority: Double = 0, @ViewBuilder content: () -> Content) {} }
public struct DynamicIslandExpandedContent<T> {}
@resultBuilder public enum DynamicIslandExpandedContentBuilder { public static func buildBlock<each C: View>(_ c: repeat DynamicIslandExpandedRegion<each C>) -> DynamicIslandExpandedContent<(repeat each C)> { fatalError() } }
public struct DynamicIsland { public init<E, L: View, T: View, M: View>(@DynamicIslandExpandedContentBuilder expanded: @escaping () -> DynamicIslandExpandedContent<E>, @ViewBuilder compactLeading: @escaping () -> L, @ViewBuilder compactTrailing: @escaping () -> T, @ViewBuilder minimal: @escaping () -> M) {} }
public struct ActivityConfiguration<Attributes: ActivityAttributes>: WidgetConfiguration { public init<C: View>(for type: Attributes.Type, @ViewBuilder content: @escaping (ActivityViewContext<Attributes>) -> C, dynamicIsland: @escaping (ActivityViewContext<Attributes>) -> DynamicIsland) {}; public var body: Never { fatalError() } }
extension View { public func activityBackgroundTint(_ color: Color?) -> some View { AnyView(self) }; public func activitySystemActionForegroundColor(_ color: Color?) -> some View { AnyView(self) } }
