@_exported import SwiftUI

public protocol Plottable { associatedtype PrimitivePlottable }
extension String: Plottable { public typealias PrimitivePlottable = String }
extension Double: Plottable { public typealias PrimitivePlottable = Double }
extension Int: Plottable { public typealias PrimitivePlottable = Int }
extension Date: Plottable { public typealias PrimitivePlottable = Date }
public struct PlottableValue<Value: Plottable> { public static func value(_ labelKey: LocalizedStringKey, _ value: Value) -> PlottableValue<Value> { fatalError() } }
@MainActor @preconcurrency public protocol ChartContent { associatedtype Body: ChartContent; @ChartContentBuilder var body: Body { get } }
extension Never: ChartContent {}
extension Optional: ChartContent where Wrapped: ChartContent { public var body: Never { fatalError() } }
extension _ConditionalContent: ChartContent where A: ChartContent, B: ChartContent { public var body: Never { fatalError() } }
public struct _ChartTuple<T>: ChartContent { public var body: Never { fatalError() } }
public struct _C: ChartContent { public var body: Never { fatalError() } }
@resultBuilder public enum ChartContentBuilder {
    public static func buildExpression<C: ChartContent>(_ content: C) -> C { content }
    public static func buildBlock<C: ChartContent>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: ChartContent>(_ content: repeat each C) -> _ChartTuple<(repeat each C)> { fatalError() }
    public static func buildIf<C: ChartContent>(_ content: C?) -> C? { content }
    public static func buildEither<A: ChartContent, B: ChartContent>(first: A) -> _ConditionalContent<A, B> { fatalError() }
    public static func buildEither<A: ChartContent, B: ChartContent>(second: B) -> _ConditionalContent<A, B> { fatalError() }
}
public struct Chart<Content: ChartContent>: View { public init(@ChartContentBuilder content: () -> Content) {}; public var body: Never { fatalError() } }
extension ForEach: ChartContent where Content: ChartContent {
    public var body: Never { fatalError() }
    public init(_ data: Data, @ChartContentBuilder content: @escaping (Data.Element) -> Content) where Data.Element: Identifiable, ID == Data.Element.ID { fatalError() }
}
public struct MarkDimension { public static let automatic = MarkDimension(); public static func ratio(_ r: CGFloat) -> MarkDimension { MarkDimension() }; public static func fixed(_ r: CGFloat) -> MarkDimension { MarkDimension() } }
public struct BarMark: ChartContent { public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, width: MarkDimension = .automatic, height: MarkDimension = .automatic) {}; public var body: Never { fatalError() } }
public struct LineMark: ChartContent { public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) {}; public var body: Never { fatalError() } }
public struct PointMark: ChartContent { public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) {}; public var body: Never { fatalError() } }
public struct RuleMark: ChartContent {
    public init<Y: Plottable>(xStart: CGFloat? = nil, xEnd: CGFloat? = nil, y: PlottableValue<Y>) {}
    public init<X: Plottable>(x: PlottableValue<X>, yStart: CGFloat? = nil, yEnd: CGFloat? = nil) {}
    public var body: Never { fatalError() }
}
public struct InterpolationMethod: Sendable { public static let monotone = InterpolationMethod(), linear = InterpolationMethod() }
public struct AnnotationPosition: Sendable { public static let automatic = AnnotationPosition(), top = AnnotationPosition(), overlay = AnnotationPosition() }
extension ChartContent {
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some ChartContent { _C() }
    public func opacity(_ o: Double) -> some ChartContent { _C() }
    public func cornerRadius(_ radius: CGFloat, style: RoundedCornerStyle = .continuous) -> some ChartContent { _C() }
    public func lineStyle(_ style: StrokeStyle) -> some ChartContent { _C() }
    public func interpolationMethod(_ method: InterpolationMethod) -> some ChartContent { _C() }
    public func symbol<V: View>(@ViewBuilder symbol: () -> V) -> some ChartContent { _C() }
    public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) -> some ChartContent { _C() }
    public func accessibilityLabel(_ label: LocalizedStringKey) -> some ChartContent { _C() }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> some ChartContent { _C() }
    public func accessibilityValue(_ value: LocalizedStringKey) -> some ChartContent { _C() }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S) -> some ChartContent { _C() }
}
@MainActor @preconcurrency public protocol AxisContent {}
@MainActor @preconcurrency public protocol AxisMark {}
extension Optional: AxisMark where Wrapped: AxisMark {}
public struct _A: AxisMark {}
public struct _AxisTuple<T>: AxisMark {}
@resultBuilder public enum AxisMarkBuilder {
    public static func buildExpression<C: AxisMark>(_ content: C) -> C { content }
    public static func buildBlock<C: AxisMark>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: AxisMark>(_ content: repeat each C) -> _AxisTuple<(repeat each C)> { fatalError() }
    public static func buildIf<C: AxisMark>(_ content: C?) -> C? { content }
}
@resultBuilder public enum AxisContentBuilder { public static func buildBlock<C: AxisContent>(_ content: C) -> C { content } }
public struct AxisMarkPosition: Sendable { public static let automatic = AxisMarkPosition(), leading = AxisMarkPosition(), trailing = AxisMarkPosition(), bottom = AxisMarkPosition() }
public struct AxisMarkPreset: Sendable { public static let automatic = AxisMarkPreset() }
public struct AxisMarkValues: Sendable { public static let automatic = AxisMarkValues(); public static func automatic(desiredCount: Int? = nil, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil) -> AxisMarkValues { AxisMarkValues() } }
public struct AxisValue { public var index: Int { 0 }; public func `as`<P: Plottable>(_ type: P.Type) -> P? { nil } }
public struct AxisMarks<Content: AxisMark>: AxisContent { public init(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic, @AxisMarkBuilder content: @escaping (AxisValue) -> Content) {} }
public struct AxisGridLine: AxisMark { public init(centered: Bool? = nil, stroke: StrokeStyle? = nil) {} }
public struct AxisValueLabel<Content: View>: AxisMark { public init(centered: Bool? = nil, anchor: UnitPoint? = nil, @ViewBuilder content: () -> Content) {} }
extension AxisValueLabel where Content == Never { public init(centered: Bool? = nil, anchor: UnitPoint? = nil) { fatalError() } }
extension AxisMark { public func font(_ font: Font?) -> some AxisMark { _A() }; public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some AxisMark { _A() } }
extension View {
    public func chartXAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { AnyView(self) }
    public func chartYAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { AnyView(self) }
    public func chartXSelection<P: Plottable>(value: Binding<P?>) -> some View { AnyView(self) }
    public func chartYScale<P: Plottable & Comparable>(domain: ClosedRange<P>) -> some View { AnyView(self) }
}
