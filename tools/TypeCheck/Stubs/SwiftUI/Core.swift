@_exported import CoreGraphics
@_exported import Foundation
@_exported import Observation
@_exported import UIKit
@_exported import UniformTypeIdentifiers

// Nur Signaturen, keine Funktion: dient der Typprüfung ohne Xcode.

@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Body { get }
}

extension Never: View { public var body: Never { fatalError() } }
extension Optional: View where Wrapped: View { public var body: Never { fatalError() } }

public protocol _Primitive: View where Body == Never {}
extension _Primitive { public var body: Never { fatalError() } }

public struct EmptyView: _Primitive { public nonisolated init() {} }
public struct TupleView<T>: _Primitive { init() {} }
public struct _ConditionalContent<A, B> { init() {} }
extension _ConditionalContent: View where A: View, B: View { public var body: Never { fatalError() } }
public struct AnyView: _Primitive { public init<V: View>(_ view: V) {} }
public struct _Mod<Content: View>: _Primitive { init() {} }

@resultBuilder public enum ViewBuilder {
    public static func buildExpression<C: View>(_ content: C) -> C { content }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: View>(_ content: repeat each C) -> TupleView<(repeat each C)> { fatalError() }
    public static func buildIf<C: View>(_ content: C?) -> C? { content }
    public static func buildEither<A: View, B: View>(first: A) -> _ConditionalContent<A, B> { fatalError() }
    public static func buildEither<A: View, B: View>(second: B) -> _ConditionalContent<A, B> { fatalError() }
    public static func buildLimitedAvailability<C: View>(_ content: C) -> AnyView { fatalError() }
}

public struct LocalizedStringKey: Equatable, ExpressibleByStringInterpolation {
    public init(_ value: String) {}
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: StringInterpolation) {}
    public struct StringInterpolation: StringInterpolationProtocol {
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ literal: String) {}
        public mutating func appendInterpolation(_ string: String) {}
        public mutating func appendInterpolation<Subject: ReferenceConvertible>(_ subject: Subject, formatter: Formatter? = nil) {}
        public mutating func appendInterpolation<Subject: NSObject>(_ subject: Subject, formatter: Formatter? = nil) {}
        public mutating func appendInterpolation(_ value: Int) {}
        public mutating func appendInterpolation(_ value: UInt) {}
        public mutating func appendInterpolation(_ value: Double) {}
        public mutating func appendInterpolation(_ value: Double, specifier: String) {}
        public mutating func appendInterpolation(_ text: Text) {}
    }
}

public struct Text: _Primitive, Equatable {
    public init(_ key: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ content: S) {}
    public init(verbatim content: String) {}
    public struct DateStyle: Equatable, Sendable { public static let time = DateStyle(), date = DateStyle(), relative = DateStyle(), offset = DateStyle(), timer = DateStyle() }
    public init(_ date: Date, style: DateStyle) {}
    public init(timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true) {}
    public func font(_ font: Font?) -> Text { self }
    public func fontWeight(_ weight: Font.Weight?) -> Text { self }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> Text { self }
    public func strikethrough(_ isActive: Bool = true, pattern: Int = 0, color: Color? = nil) -> Text { self }
    public func monospacedDigit() -> Text { self }
    public func bold() -> Text { self }
    public static func + (a: Text, b: Text) -> Text { a }
}

public struct Font: Hashable, Sendable {
    public enum TextStyle: CaseIterable, Sendable { case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2 }
    public struct Weight: Hashable, Sendable { public static let light = Weight(), regular = Weight(), medium = Weight(), semibold = Weight(), bold = Weight(), heavy = Weight(), black = Weight() }
    public struct Width: Hashable, Sendable { public static let compressed = Width(), condensed = Width(), standard = Width(), expanded = Width() }
    public enum Design: Hashable, Sendable { case `default`, serif, rounded, monospaced }
    public static let largeTitle = Font(), title = Font(), title2 = Font(), title3 = Font(), headline = Font(), subheadline = Font(), body = Font(), callout = Font(), footnote = Font(), caption = Font(), caption2 = Font()
    public static func system(_ style: TextStyle, design: Design? = nil, weight: Weight? = nil) -> Font { Font() }
    public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font() }
    public func width(_ width: Width) -> Font { self }
    public func weight(_ weight: Weight) -> Font { self }
    public func monospacedDigit() -> Font { self }
    public func bold() -> Font { self }
}

public struct Image: _Primitive, Equatable {
    public init(systemName: String) {}
    public init(uiImage: UIImage) {}
    public init(_ name: String, bundle: Bundle? = nil) {}
    public enum Scale: Hashable, Sendable { case small, medium, large }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: Int = 0) -> Image { self }
}

public protocol ShapeStyle: Sendable {}
public struct Color: _Primitive, ShapeStyle, Hashable {
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {}
    public init(uiColor: UIColor) {}
    public init(_ name: String, bundle: Bundle? = nil) {}
    public static let clear = Color(red: 0, green: 0, blue: 0), black = clear, white = clear, red = clear, blue = clear, green = clear, primary = clear, secondary = clear
    public func opacity(_ opacity: Double) -> Color { self }
}
extension ShapeStyle where Self == Color {
    public static var white: Color { .clear }
    public static var black: Color { .clear }
    public static var clear: Color { fatalError() }
    public static var primary: Color { fatalError() }
}
public struct HierarchicalShapeStyle: ShapeStyle {}
extension ShapeStyle where Self == HierarchicalShapeStyle { public static var secondary: HierarchicalShapeStyle { fatalError() }; public static var tertiary: HierarchicalShapeStyle { fatalError() } }
public struct Material: ShapeStyle {}
extension ShapeStyle where Self == Material { public static var bar: Material { fatalError() }; public static var ultraThinMaterial: Material { fatalError() }; public static var regularMaterial: Material { fatalError() } }

// MARK: Shapes

public struct Path: Shape, Equatable, Sendable {
    public init() {}
    public init(ellipseIn rect: CGRect) {}
    public init(_ rect: CGRect) {}
    public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}
    public init(_ callback: (inout Path) -> Void) {}
    public mutating func move(to end: CGPoint) {}
    public mutating func addLine(to end: CGPoint) {}
    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {}
    public mutating func addPath(_ path: Path, transform: CGAffineTransform = .identity) {}
    public mutating func closeSubpath() {}
    public func applying(_ transform: CGAffineTransform) -> Path { self }
    public nonisolated func path(in rect: CGRect) -> Path { self }
    public typealias Body = _ShapeView<Path, Color>
}
public enum RoundedCornerStyle: Sendable { case circular, continuous }
public struct FillStyle: Equatable, Sendable { public init(eoFill: Bool = false, antialiased: Bool = true) {} }
public struct StrokeStyle: Equatable, Sendable {
    public enum LineCap: Sendable { case butt, round, square }
    public enum LineJoin: Sendable { case miter, round, bevel }
    public init(lineWidth: CGFloat = 1, lineCap: LineCap = .butt, lineJoin: LineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) {}
}
public protocol Shape: Sendable, View { nonisolated func path(in rect: CGRect) -> Path }
extension Shape where Body == _ShapeView<Self, Color> { public var body: _ShapeView<Self, Color> { fatalError() } }
public struct _ShapeView<S: Shape, Style: ShapeStyle>: _Primitive { init() {} }
public protocol InsettableShape: Shape { associatedtype InsetShape: InsettableShape; nonisolated func inset(by amount: CGFloat) -> InsetShape }
extension Shape {
    public func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> some View { _ShapeView<Self, S>() }
    public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> some View { _ShapeView<Self, S>() }
    public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> some View { _ShapeView<Self, S>() }
}
extension InsettableShape {
    public func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> some View { _ShapeView<Self, S>() }
    public func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View { _ShapeView<Self, S>() }
}
public struct Rectangle: InsettableShape { public nonisolated init() {}; public nonisolated func path(in rect: CGRect) -> Path { Path() }; public nonisolated func inset(by amount: CGFloat) -> Rectangle { self }; public typealias Body = _ShapeView<Rectangle, Color> }
public struct Capsule: InsettableShape { public nonisolated init(style: RoundedCornerStyle = .continuous) {}; public nonisolated func path(in rect: CGRect) -> Path { Path() }; public nonisolated func inset(by amount: CGFloat) -> Capsule { self }; public typealias Body = _ShapeView<Capsule, Color> }
public struct Circle: InsettableShape { public nonisolated init() {}; public nonisolated func path(in rect: CGRect) -> Path { Path() }; public nonisolated func inset(by amount: CGFloat) -> Circle { self }; public typealias Body = _ShapeView<Circle, Color> }
public struct RoundedRectangle: InsettableShape {
    public nonisolated init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}
    public nonisolated func path(in rect: CGRect) -> Path { Path() }
    public nonisolated func inset(by amount: CGFloat) -> RoundedRectangle { self }
    public typealias Body = _ShapeView<RoundedRectangle, Color>
}
extension Shape where Self == Capsule { public static var capsule: Capsule { Capsule() } }
extension Shape where Self == Circle { public static var circle: Circle { Circle() } }
extension Shape where Self == Rectangle { public static var rect: Rectangle { Rectangle() } }
extension Shape where Self == RoundedRectangle { public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> RoundedRectangle { fatalError() } }

// MARK: Geometrie

public struct Alignment: Equatable, Sendable { public static let center = Alignment(), leading = Alignment(), trailing = Alignment(), top = Alignment(), bottom = Alignment(), topLeading = Alignment(), topTrailing = Alignment(), bottomLeading = Alignment(), bottomTrailing = Alignment() }
public struct HorizontalAlignment: Equatable, Sendable { public static let leading = HorizontalAlignment(), center = HorizontalAlignment(), trailing = HorizontalAlignment() }
public struct VerticalAlignment: Equatable, Sendable { public static let top = VerticalAlignment(), center = VerticalAlignment(), bottom = VerticalAlignment(), firstTextBaseline = VerticalAlignment(), lastTextBaseline = VerticalAlignment() }
public enum TextAlignment: Hashable, CaseIterable, Sendable { case leading, center, trailing }
public enum HorizontalEdge: Int8, Hashable, Sendable { case leading, trailing }
public enum VerticalEdge: Int8, Hashable, Sendable { case top, bottom }
public enum Edge: Int8, Hashable, Sendable {
    case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1), leading = Set(rawValue: 2), bottom = Set(rawValue: 4), trailing = Set(rawValue: 8), all = Set(rawValue: 15), horizontal = Set(rawValue: 10), vertical = Set(rawValue: 5) }
}
public struct EdgeInsets: Equatable, Sendable { public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {}; public init() {} }
public enum Axis: Int8, Sendable { case horizontal, vertical
    public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2) } }
public struct Angle: Hashable, Sendable { public static func degrees(_ degrees: Double) -> Angle { Angle() }; public static func radians(_ radians: Double) -> Angle { Angle() } }
public struct UnitPoint: Hashable, Sendable { public static let center = UnitPoint(), top = UnitPoint(), bottom = UnitPoint(), leading = UnitPoint(), trailing = UnitPoint() }
public enum ContentMode: Hashable, CaseIterable, Sendable { case fit, fill }
public struct GeometryProxy { public var size: CGSize { .zero } }
public struct GeometryReader<Content: View>: _Primitive { public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) {} }

public struct ProposedViewSize: Equatable, Sendable { public var width: CGFloat?, height: CGFloat?; public init(width: CGFloat?, height: CGFloat?) {}; public init(_ size: CGSize) {}; public static let unspecified = ProposedViewSize(width: nil, height: nil) }
public struct LayoutSubview { public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { .zero }; public func place(at position: CGPoint, anchor: UnitPoint = .center, proposal: ProposedViewSize) {} }
public struct LayoutSubviews: RandomAccessCollection { public var startIndex: Int { 0 }; public var endIndex: Int { 0 }; public subscript(i: Int) -> LayoutSubview { fatalError() } }
@preconcurrency public protocol Layout: Sendable {
    associatedtype Cache = Void
    typealias Subviews = LayoutSubviews
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache)
}
extension Layout { @MainActor public func callAsFunction<V: View>(@ViewBuilder _ content: () -> V) -> some View { _Mod<V>() } }

public struct GraphicsContext {
    public struct Shading { public static func color(_ color: Color) -> Shading { Shading() } }
    public func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) {}
    public func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {}
    public func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) {}
    public mutating func translateBy(x: CGFloat, y: CGFloat) {}
    public mutating func scaleBy(x: CGFloat, y: CGFloat) {}
}
public struct Canvas: _Primitive { public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {} }

// MARK: Zustand

@propertyWrapper public struct State<Value> {
    public init(wrappedValue value: Value) {}
    public init(initialValue value: Value) {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
}
extension State where Value: ExpressibleByNilLiteral { public init() {} }
@propertyWrapper @dynamicMemberLookup public struct Binding<Value> {
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {}
    public static func constant(_ value: Value) -> Binding<Value> { fatalError() }
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { self }
    public init(projectedValue: Binding<Value>) {}
    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> { fatalError() }
}
extension Binding: Identifiable where Value: Identifiable { public var id: Value.ID { fatalError() } }
extension Binding: Sequence where Value: MutableCollection { public typealias Element = Binding<Value.Element>; public typealias Iterator = IndexingIterator<Binding<Value>>; public typealias SubSequence = Slice<Binding<Value>> }
extension Binding: Collection where Value: MutableCollection {
    public typealias Index = Value.Index
    public typealias Indices = Value.Indices
    public var startIndex: Value.Index { fatalError() }
    public var endIndex: Value.Index { fatalError() }
    public var indices: Value.Indices { fatalError() }
    public func index(after i: Value.Index) -> Value.Index { fatalError() }
    public subscript(position: Value.Index) -> Binding<Value.Element> { fatalError() }
}
extension Binding: BidirectionalCollection where Value: BidirectionalCollection & MutableCollection { public func index(before i: Value.Index) -> Value.Index { fatalError() } }
extension Binding: RandomAccessCollection where Value: MutableCollection & RandomAccessCollection {}
@propertyWrapper @dynamicMemberLookup public struct Bindable<Value> {
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Bindable<Value> { self }
    init(marker: Void) { fatalError() }
}
extension Bindable where Value: AnyObject & Observable {
    public init(wrappedValue: Value) { self.init(marker: ()) }
    public init(_ value: Value) { self.init(marker: ()) }
    public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> { fatalError() }
}
@propertyWrapper public struct Environment<Value> {
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {}
    public var wrappedValue: Value { fatalError() }
}
extension Environment where Value: AnyObject & Observable { public init(_ type: Value.Type) {} }
@propertyWrapper public struct AppStorage<Value> { init(marker: Void) { fatalError() }; public var wrappedValue: Value { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding<Value> { fatalError() } }
extension AppStorage where Value == Bool { public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) { self.init(marker: ()) } }
@propertyWrapper public struct FocusState<Value: Hashable> {
    @propertyWrapper public struct Binding { init(marker: Void) { fatalError() }; public var wrappedValue: Value { get { fatalError() } nonmutating set {} }; public var projectedValue: Binding { self } }
    public init() where Value == Bool {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: FocusState<Value>.Binding { fatalError() }
}
@MainActor public struct DismissAction { public func callAsFunction() {} }
public enum ScenePhase: Comparable, Sendable { case background, inactive, active }
public enum ColorScheme: CaseIterable, Sendable { case light, dark }
public enum EditMode: Sendable { case inactive, transient, active }
public struct EnvironmentValues {
    public var scenePhase: ScenePhase { get { fatalError() } set {} }
    public var dismiss: DismissAction { fatalError() }
    public var accessibilityReduceMotion: Bool { false }
    public var isEnabled: Bool { get { true } set {} }
    public var editMode: Binding<EditMode>? { get { nil } set {} }
    public var calendar: Calendar { get { fatalError() } set {} }
    public var locale: Locale { get { fatalError() } set {} }
    public var colorScheme: ColorScheme { get { .light } set {} }
}

public struct Transaction {}
public struct Animation: Equatable, Sendable {
    public static let snappy = Animation(), smooth = Animation(), bouncy = Animation(), easeInOut = Animation(), easeOut = Animation(), `default` = Animation()
    public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0) -> Animation { Animation() }
    public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0, blendDuration: Double = 0) -> Animation { Animation() }
    public static func easeInOut(duration: TimeInterval) -> Animation { Animation() }
    public static func linear(duration: TimeInterval) -> Animation { Animation() }
}
@discardableResult public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result { try body() }

public struct AnyTransition: Sendable {
    public static let opacity = AnyTransition(), slide = AnyTransition(), identity = AnyTransition()
    public static func move(edge: Edge) -> AnyTransition { AnyTransition() }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { AnyTransition() }
    public func combined(with other: AnyTransition) -> AnyTransition { self }
}
public struct ContentTransition: Equatable, Sendable { public static func numericText(countsDown: Bool = false) -> ContentTransition { ContentTransition() }; public static let opacity = ContentTransition() }
