@_exported import CoreGraphics
@_exported import Foundation
@_exported import Observation
@_exported import UIKit
@_exported import UniformTypeIdentifiers

// Signaturen wie in SwiftUI, dahinter die kleine Nachbildung aus Engine.swift.

@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Body { get }
    func _nodes(_ e: _Env) -> [_Node]
}
extension View {
    public func _nodes(_ e: _Env) -> [_Node] {
        let own = e.at(String(describing: Self.self).prefix(60).description)
        _Runtime.bind(self, own)
        return _Runtime.scoped(own) { body._nodes(own) }
    }
    func _one(_ e: _Env) -> _Node { let n = _nodes(e); return n.count == 1 ? n[0] : _Stack(axis: e.axis, spacing: nil, alignment: .center, n) }
}
extension Never: View { public var body: Never { fatalError() } }
extension Optional: View where Wrapped: View { public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { map { $0._nodes(e.at("1")) } ?? [] } }

public protocol _Primitive: View where Body == Never {}
extension _Primitive { public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { [] } }

public struct EmptyView: _Primitive { public nonisolated init() {} }
public struct TupleView<T>: _Primitive { let make: [@MainActor (_Env) -> [_Node]]; public func _nodes(_ e: _Env) -> [_Node] { make.enumerated().flatMap { $1(e.at("\($0)")) } } }
public enum _ConditionalContent<A, B> { case a(A), b(B) }
extension _ConditionalContent: View where A: View, B: View { public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { switch self { case let .a(v): v._nodes(e.at("a")); case let .b(v): v._nodes(e.at("b")) } } }
public struct AnyView: _Primitive { let make: @MainActor (_Env) -> [_Node]; public init<V: View>(_ view: V) { make = { view._nodes($0) } }; init(_ make: @escaping @MainActor (_Env) -> [_Node]) { self.make = make }; public func _nodes(_ e: _Env) -> [_Node] { make(e) } }

@MainActor @preconcurrency @resultBuilder public enum ViewBuilder {
    public static func buildExpression<C: View>(_ content: C) -> C { content }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: View>(_ content: repeat each C) -> TupleView<(repeat each C)> {
        var list: [@MainActor (_Env) -> [_Node]] = []
        func add<V: View>(_ v: V) { list.append { v._nodes($0) } }
        repeat add(each content)
        return TupleView(make: list)
    }
    public static func buildIf<C: View>(_ content: C?) -> C? { content }
    public static func buildEither<A: View, B: View>(first: A) -> _ConditionalContent<A, B> { .a(first) }
    public static func buildEither<A: View, B: View>(second: B) -> _ConditionalContent<A, B> { .b(second) }
    public static func buildLimitedAvailability<C: View>(_ content: C) -> AnyView { AnyView(content) }
}

public struct LocalizedStringKey: Equatable, ExpressibleByStringInterpolation {
    let text: String
    public init(_ value: String) { text = value }
    public init(stringLiteral value: String) { text = value }
    public init(stringInterpolation: StringInterpolation) { text = stringInterpolation.text }
    public struct StringInterpolation: StringInterpolationProtocol {
        var text = ""
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ literal: String) { text += literal }
        public mutating func appendInterpolation(_ string: String) { text += string }
        public mutating func appendInterpolation<Subject: ReferenceConvertible>(_ subject: Subject, formatter: Formatter? = nil) { text += "\(subject)" }
        public mutating func appendInterpolation<Subject: NSObject>(_ subject: Subject, formatter: Formatter? = nil) { text += "\(subject)" }
        public mutating func appendInterpolation(_ value: Int) { text += "\(value)" }
        public mutating func appendInterpolation(_ value: UInt) { text += "\(value)" }
        public mutating func appendInterpolation(_ value: Double) { text += "\(value)" }
        public mutating func appendInterpolation(_ value: Double, specifier: String) { text += "\(value)" }
        public mutating func appendInterpolation(_ value: Text) { text += value.text }
    }
}

public struct Text: _Primitive, Equatable {
    var text: String, changes: [(inout _Env) -> Void] = []
    public static func == (a: Text, b: Text) -> Bool { a.text == b.text }
    public init(_ key: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil) { text = key.text }
    @_disfavoredOverload public init<S: StringProtocol>(_ content: S) { text = String(content) }
    public init(verbatim content: String) { text = content }
    public struct DateStyle: Equatable, Sendable { public static let time = DateStyle(), date = DateStyle(), relative = DateStyle(), offset = DateStyle(), timer = DateStyle() }
    public init(_ date: Date, style: DateStyle) { let s = Int(abs(Date().timeIntervalSince(date))); text = s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60) }
    public init(timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true) { let s = max(0, Int(timerInterval.upperBound.timeIntervalSinceNow)); text = String(format: "%d:%02d", s / 60, s % 60) }
    private func with(_ c: @escaping (inout _Env) -> Void) -> Text { var t = self; t.changes.append(c); return t }
    public func font(_ font: Font?) -> Text { with { if let font { $0.font = font } } }
    public func fontWeight(_ weight: Font.Weight?) -> Text { with { $0.weight = weight } }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> Text { with { $0.color = style } }
    public func strikethrough(_ isActive: Bool = true, pattern: Int = 0, color: Color? = nil) -> Text { with { $0.strike = isActive } }
    public func monospacedDigit() -> Text { with { $0.mono = true } }
    public func bold() -> Text { with { $0.weight = .bold } }
    public static func + (a: Text, b: Text) -> Text { var t = a; t.text += b.text; return t }
    // Innere Änderungen gewinnen, darum in umgekehrter Reihenfolge angewandt.
    public func _nodes(_ e: _Env) -> [_Node] { var e = e; for c in changes.reversed() { c(&e) }; return [_TextNode(text, e)] }
}

public struct Font: Hashable, Sendable {
    public enum TextStyle: CaseIterable, Sendable { case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2 }
    public struct Weight: Hashable, Sendable { let value: Int?; public static let light = Weight(value: 300), regular = Weight(value: 400), medium = Weight(value: 500), semibold = Weight(value: 600), bold = Weight(value: 700), heavy = Weight(value: 800), black = Weight(value: 900) }
    public struct Width: Hashable, Sendable { let wide: Bool; public static let compressed = Width(wide: false), condensed = Width(wide: false), standard = Width(wide: false), expanded = Width(wide: true) }
    public enum Design: Hashable, Sendable { case `default`, serif, rounded, monospaced }
    var points: CGFloat, weight = Weight.regular, isWide = false, mono = false
    var svgWeight: Int { let v = weight.value ?? 400; return isWide ? max(700, min(800, v)) : max(400, min(800, v)) }
    var key: String { (isWide ? "x" : "n") + "\(svgWeight)" }
    static func points(_ s: TextStyle) -> CGFloat { switch s { case .largeTitle: 34; case .title: 28; case .title2: 22; case .title3: 20; case .headline, .body: 17; case .callout: 16; case .subheadline: 15; case .footnote: 13; case .caption: 12; case .caption2: 11 } }
    public static let largeTitle = Font(points: 34), title = Font(points: 28), title2 = Font(points: 22), title3 = Font(points: 20), headline = Font(points: 17, weight: .semibold), subheadline = Font(points: 15), body = Font(points: 17), callout = Font(points: 16), footnote = Font(points: 13), caption = Font(points: 12), caption2 = Font(points: 11)
    public static func system(_ style: TextStyle, design: Design? = nil, weight: Weight? = nil) -> Font { Font(points: points(style), weight: weight ?? (style == .headline ? .semibold : .regular)) }
    public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font(points: size, weight: weight ?? .regular) }
    public func width(_ width: Width) -> Font { var f = self; f.isWide = width.wide; return f }
    public func weight(_ weight: Weight) -> Font { var f = self; f.weight = weight; return f }
    public func monospacedDigit() -> Font { var f = self; f.mono = true; return f }
    public func bold() -> Font { weight(.bold) }
}

public struct Image: _Primitive, Equatable {
    enum Kind: Equatable { case symbol(String), asset(String), picture }
    let kind: Kind; var isResizable = false
    public init(systemName: String) { kind = .symbol(systemName) }
    public init(uiImage: UIImage) { kind = .picture }
    public init(_ name: String, bundle: Bundle? = nil) { kind = .asset(name) }
    public enum Scale: Hashable, Sendable { case small, medium, large }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: Int = 0) -> Image { var i = self; i.isResizable = true; return i }
    public func _nodes(_ e: _Env) -> [_Node] {
        switch kind {
        case let .symbol(name): [_IconNode(name, e)]
        case let .asset(name): [_IconNode(name, e, fixed: 24)]
        case .picture: [_ShapeNode(path: { Path($0) }, style: Color(red: 0.6, green: 0.62, blue: 0.6), line: nil, env: e)]
        }
    }
}

public protocol ShapeStyle: Sendable { @MainActor func _paint(_ kind: String, _ e: _Env) -> String }
extension ShapeStyle { @MainActor public func _paint(_ kind: String, _ e: _Env) -> String { "\(kind)=\"#888\"" } }
public struct Color: _Primitive, ShapeStyle, Hashable {
    let ui: UIColor, alpha: Double
    init(_ ui: UIColor, _ alpha: Double) { self.ui = ui; self.alpha = alpha }
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) { ui = UIColor(red: red, green: green, blue: blue, alpha: 1); alpha = opacity }
    public init(uiColor: UIColor) { ui = uiColor; alpha = 1 }
    public init(_ name: String, bundle: Bundle? = nil) { ui = .clear; alpha = 1 }
    public static let clear = Color(red: 0, green: 0, blue: 0, opacity: 0), black = Color(red: 0, green: 0, blue: 0), white = Color(red: 1, green: 1, blue: 1), red = Color(red: 1, green: 0.23, blue: 0.19), blue = Color(red: 0, green: 0.48, blue: 1), green = Color(red: 0.2, green: 0.78, blue: 0.35), primary = _label, secondary = Color(red: 0.55, green: 0.55, blue: 0.58)
    static let _label = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 1, green: 1, blue: 1, alpha: 1) : UIColor(red: 0, green: 0, blue: 0, alpha: 1) })
    public func opacity(_ opacity: Double) -> Color { Color(ui, alpha * opacity) }
    func hex(_ e: _Env) -> (String, Double) {
        var c = ui
        while let p = c.provider { c = p(UITraitCollection(e.values.colorScheme == .dark ? .dark : .light)) }
        func b(_ v: CGFloat) -> Int { Int((max(0, min(1, v)) * 255).rounded()) }
        return (String(format: "#%02X%02X%02X", b(c.rgba.0), b(c.rgba.1), b(c.rgba.2)), alpha * Double(c.rgba.3))
    }
    @MainActor public func _paint(_ kind: String, _ e: _Env) -> String { let (h, a) = hex(e); return "\(kind)=\"\(h)\"" + (a < 1 ? " \(kind)-opacity=\"\(String(format: "%.3f", a))\"" : "") }
    public func _nodes(_ e: _Env) -> [_Node] { [_ShapeNode(path: { Path($0) }, style: self, line: nil, env: e)] }
}
extension ShapeStyle where Self == Color {
    public static var white: Color { Color(red: 1, green: 1, blue: 1) }
    public static var black: Color { Color(red: 0, green: 0, blue: 0) }
    public static var clear: Color { Color(red: 0, green: 0, blue: 0, opacity: 0) }
    public static var primary: Color { Color(red: 0, green: 0, blue: 0) }
}
public struct HierarchicalShapeStyle: ShapeStyle { @MainActor public func _paint(_ kind: String, _ e: _Env) -> String { Color.secondary._paint(kind, e) } }
extension ShapeStyle where Self == HierarchicalShapeStyle { public static var secondary: HierarchicalShapeStyle { HierarchicalShapeStyle() }; public static var tertiary: HierarchicalShapeStyle { HierarchicalShapeStyle() } }
public struct Material: ShapeStyle { @MainActor public func _paint(_ kind: String, _ e: _Env) -> String { "\(kind)=\"\(e.values.colorScheme == .dark ? "#161618" : "#F9F9F9")\" \(kind)-opacity=\"0.96\"" } }
extension ShapeStyle where Self == Material { public static var bar: Material { Material() }; public static var ultraThinMaterial: Material { Material() }; public static var regularMaterial: Material { Material() } }

// MARK: Formen

public struct Path: Shape, Equatable, Sendable {
    public var svg = "", start = CGPoint.zero
    enum El: Equatable, Sendable { case move(CGPoint), line(CGPoint), curve(CGPoint, CGPoint, CGPoint), close }
    var els: [El] = [] { didSet {} }
    public init() {}
    private mutating func put(_ e: El) {
        els.append(e)
        switch e {
        case let .move(p): svg += "M\(_f(p.x)) \(_f(p.y))"
        case let .line(p): svg += "L\(_f(p.x)) \(_f(p.y))"
        case let .curve(a, b, c): svg += "C\(_f(a.x)) \(_f(a.y)) \(_f(b.x)) \(_f(b.y)) \(_f(c.x)) \(_f(c.y))"
        case .close: svg += "Z"
        }
    }
    public init(ellipseIn r: CGRect) { self.init(roundedRect: r, radii: CGSize(width: r.width / 2, height: r.height / 2)) }
    public init(_ r: CGRect) { move(to: CGPoint(x: r.minX, y: r.minY)); addLine(to: CGPoint(x: r.maxX, y: r.minY)); addLine(to: CGPoint(x: r.maxX, y: r.maxY)); addLine(to: CGPoint(x: r.minX, y: r.maxY)); closeSubpath() }
    public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { let c = max(0, min(cornerRadius, rect.width / 2, rect.height / 2)); self.init(roundedRect: rect, radii: CGSize(width: c, height: c)) }
    init(roundedRect r: CGRect, radii c: CGSize) {
        let k: CGFloat = 0.5523, x = c.width, y = c.height
        func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint { CGPoint(x: a, y: b) }
        move(to: p(r.minX + x, r.minY)); addLine(to: p(r.maxX - x, r.minY)); addCurve(to: p(r.maxX, r.minY + y), control1: p(r.maxX - x + x * k, r.minY), control2: p(r.maxX, r.minY + y - y * k))
        addLine(to: p(r.maxX, r.maxY - y)); addCurve(to: p(r.maxX - x, r.maxY), control1: p(r.maxX, r.maxY - y + y * k), control2: p(r.maxX - x + x * k, r.maxY))
        addLine(to: p(r.minX + x, r.maxY)); addCurve(to: p(r.minX, r.maxY - y), control1: p(r.minX + x - x * k, r.maxY), control2: p(r.minX, r.maxY - y + y * k))
        addLine(to: p(r.minX, r.minY + y)); addCurve(to: p(r.minX + x, r.minY), control1: p(r.minX, r.minY + y - y * k), control2: p(r.minX + x - x * k, r.minY)); closeSubpath()
    }
    public init(_ callback: (inout Path) -> Void) { callback(&self) }
    public mutating func move(to end: CGPoint) { put(.move(end)) }
    public mutating func addLine(to end: CGPoint) { put(.line(end)) }
    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) { put(.curve(control1, control2, end)) }
    public mutating func addPath(_ path: Path, transform: CGAffineTransform = .identity) { for e in path.applying(transform).els { put(e) } }
    public mutating func closeSubpath() { put(.close) }
    public func applying(_ t: CGAffineTransform) -> Path {
        if t == .identity { return self }
        var r = Path()
        for e in els { switch e { case let .move(p): r.put(.move(t.apply(p))); case let .line(p): r.put(.line(t.apply(p))); case let .curve(a, b, c): r.put(.curve(t.apply(a), t.apply(b), t.apply(c))); case .close: r.put(.close) } }
        return r
    }
    public nonisolated func path(in rect: CGRect) -> Path { self }
    public typealias Body = _ShapeView<Path, Color>
}
public enum RoundedCornerStyle: Sendable { case circular, continuous }
public struct FillStyle: Equatable, Sendable { let eo: Bool; public init(eoFill: Bool = false, antialiased: Bool = true) { eo = eoFill } }
public struct StrokeStyle: Equatable, Sendable {
    public enum LineCap: String, Sendable { case butt, round, square }
    public enum LineJoin: String, Sendable { case miter, round, bevel }
    let width: CGFloat, cap: LineCap, join: LineJoin, dash: [CGFloat]
    public init(lineWidth: CGFloat = 1, lineCap: LineCap = .butt, lineJoin: LineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) { width = lineWidth; cap = lineCap; join = lineJoin; self.dash = dash }
    var svg: String { "stroke-width=\"\(String(format: "%.4f", Double(width)))\" stroke-linecap=\"\(cap.rawValue)\" stroke-linejoin=\"\(join.rawValue)\"" + (dash.isEmpty ? "" : " stroke-dasharray=\"\(dash.map(_f).joined(separator: " "))\"") }
}
public protocol Shape: Sendable, View { nonisolated func path(in rect: CGRect) -> Path }
extension Shape where Body == _ShapeView<Self, Color> { public var body: _ShapeView<Self, Color> { _ShapeView(shape: self, style: nil) } }
public struct _ShapeView<S: Shape, Style: ShapeStyle>: _Primitive {
    let shape: S, style: Style?; var line: StrokeStyle?, inset: CGFloat = 0, eo = false
    public func _nodes(_ e: _Env) -> [_Node] { [_ShapeNode(path: { shape.path(in: $0) }, style: style ?? e.color ?? Color._label, line: line, inset: inset, eo: eo, env: e)] }
}
public protocol InsettableShape: Shape { associatedtype InsetShape: InsettableShape; nonisolated func inset(by amount: CGFloat) -> InsetShape }
extension Shape {
    public func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> some View { _ShapeView(shape: self, style: content, eo: style.eo) }
    public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> some View { _ShapeView(shape: self, style: content, line: style) }
    public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> some View { _ShapeView(shape: self, style: content, line: StrokeStyle(lineWidth: lineWidth)) }
}
extension InsettableShape {
    public func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> some View { _ShapeView(shape: self, style: content, line: style, inset: style.width / 2) }
    public func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View { _ShapeView(shape: self, style: content, line: StrokeStyle(lineWidth: lineWidth), inset: lineWidth / 2) }
}
public struct Rectangle: InsettableShape { public nonisolated init() {}; public nonisolated func path(in rect: CGRect) -> Path { Path(rect) }; public nonisolated func inset(by amount: CGFloat) -> Rectangle { self }; public typealias Body = _ShapeView<Rectangle, Color> }
public struct Capsule: InsettableShape { public nonisolated init(style: RoundedCornerStyle = .continuous) {}; public nonisolated func path(in r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: min(r.width, r.height) / 2) }; public nonisolated func inset(by amount: CGFloat) -> Capsule { self }; public typealias Body = _ShapeView<Capsule, Color> }
public struct Circle: InsettableShape { public nonisolated init() {}; public nonisolated func path(in r: CGRect) -> Path { let s = min(r.width, r.height); return Path(ellipseIn: CGRect(x: r.midX - s / 2, y: r.midY - s / 2, width: s, height: s)) }; public nonisolated func inset(by amount: CGFloat) -> Circle { self }; public typealias Body = _ShapeView<Circle, Color> }
public struct RoundedRectangle: InsettableShape {
    let radius: CGFloat
    public nonisolated init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { radius = cornerRadius }
    public nonisolated func path(in rect: CGRect) -> Path { Path(roundedRect: rect, cornerRadius: radius) }
    public nonisolated func inset(by amount: CGFloat) -> RoundedRectangle { self }
    public typealias Body = _ShapeView<RoundedRectangle, Color>
}
extension Shape where Self == Capsule { public static var capsule: Capsule { Capsule() } }
extension Shape where Self == Circle { public static var circle: Circle { Circle() } }
extension Shape where Self == Rectangle { public static var rect: Rectangle { Rectangle() } }
extension Shape where Self == RoundedRectangle { public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius, style: style) } }

// MARK: Maße

public struct Alignment: Equatable, Sendable { let fx: CGFloat, fy: CGFloat; public static let center = Alignment(fx: 0.5, fy: 0.5), leading = Alignment(fx: 0, fy: 0.5), trailing = Alignment(fx: 1, fy: 0.5), top = Alignment(fx: 0.5, fy: 0), bottom = Alignment(fx: 0.5, fy: 1), topLeading = Alignment(fx: 0, fy: 0), topTrailing = Alignment(fx: 1, fy: 0), bottomLeading = Alignment(fx: 0, fy: 1), bottomTrailing = Alignment(fx: 1, fy: 1) }
public struct HorizontalAlignment: Equatable, Sendable { let fx: CGFloat; public static let leading = HorizontalAlignment(fx: 0), center = HorizontalAlignment(fx: 0.5), trailing = HorizontalAlignment(fx: 1) }
public enum VerticalAlignment: Equatable, Sendable { case top, center, bottom, firstTextBaseline, lastTextBaseline }
public enum TextAlignment: Hashable, CaseIterable, Sendable { case leading, center, trailing }
public enum HorizontalEdge: Int8, Hashable, Sendable { case leading, trailing }
public enum VerticalEdge: Int8, Hashable, Sendable { case top, bottom }
public enum Edge: Int8, Hashable, Sendable {
    case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1), leading = Set(rawValue: 2), bottom = Set(rawValue: 4), trailing = Set(rawValue: 8), all = Set(rawValue: 15), horizontal = Set(rawValue: 10), vertical = Set(rawValue: 5) }
}
public struct EdgeInsets: Equatable, Sendable { public var top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0; public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) { self.top = top; self.leading = leading; self.bottom = bottom; self.trailing = trailing }; public init() {} }
public enum Axis: Int8, Sendable { case horizontal, vertical
    public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2) } }
public struct Angle: Hashable, Sendable { let deg: Double; public static func degrees(_ degrees: Double) -> Angle { Angle(deg: degrees) }; public static func radians(_ radians: Double) -> Angle { Angle(deg: radians * 180 / .pi) } }
public struct UnitPoint: Hashable, Sendable { let x: CGFloat, y: CGFloat; public static let center = UnitPoint(x: 0.5, y: 0.5), top = UnitPoint(x: 0.5, y: 0), bottom = UnitPoint(x: 0.5, y: 1), leading = UnitPoint(x: 0, y: 0.5), trailing = UnitPoint(x: 1, y: 0.5), topLeading = UnitPoint(x: 0, y: 0), topTrailing = UnitPoint(x: 1, y: 0), bottomLeading = UnitPoint(x: 0, y: 1), bottomTrailing = UnitPoint(x: 1, y: 1) }
public enum ContentMode: Hashable, CaseIterable, Sendable { case fit, fill }
public struct GeometryProxy { public let size: CGSize }
@MainActor final class _Lazy: _Node {
    let make: @MainActor (CGSize) -> [_Node]
    init(_ make: @escaping @MainActor (CGSize) -> [_Node]) { self.make = make }
    override func size(_ p: _Proposal) -> CGSize { CGSize(width: p.w ?? 10, height: p.h ?? 10) }
    override func draw(_ r: CGRect, _ o: _SVG) { let s = _Stack(axis: 2, spacing: 0, alignment: .topLeading, make(r.size)); let z = s.size(_Proposal(w: r.width, h: r.height)); s.draw(CGRect(origin: r.origin, size: z), o) }
}
public struct LinearGradient: _Primitive {
    let colors: [Color], start: UnitPoint, end: UnitPoint
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) { self.colors = colors; start = startPoint; end = endPoint }
    public func _nodes(_ e: _Env) -> [_Node] { [_GradientNode(self, e)] }
}
@MainActor private final class _GradientNode: _Node {
    let gradient: LinearGradient, env: _Env
    init(_ gradient: LinearGradient, _ env: _Env) { self.gradient = gradient; self.env = env }
    override func size(_ p: _Proposal) -> CGSize { CGSize(width: p.w ?? 10, height: p.h ?? 10) }
    override func draw(_ r: CGRect, _ o: _SVG) {
        let g = gradient, id = "g\(o.defs.count)"
        let stops = g.colors.enumerated().map { i, c in let (hex, alpha) = c.hex(env); return "<stop offset=\"\(_f(CGFloat(i) / CGFloat(max(1, g.colors.count - 1))))\" stop-color=\"\(hex)\" stop-opacity=\"\(_f(alpha))\"/>" }.joined()
        o.defs.append("<linearGradient id=\"\(id)\" x1=\"\(_f(g.start.x))\" y1=\"\(_f(g.start.y))\" x2=\"\(_f(g.end.x))\" y2=\"\(_f(g.end.y))\">\(stops)</linearGradient>")
        o.add("<path d=\"\(Path(r).svg)\" fill=\"url(#\(id))\"/>")
    }
}
public struct ViewThatFits<Content: View>: _Primitive {
    let content: Content
    public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) { self.content = content() }
    public func _nodes(_ e: _Env) -> [_Node] { [_FittingNode(content._nodes(e))] }
}
@MainActor private final class _FittingNode: _Node {
    let kids: [_Node]
    init(_ kids: [_Node]) { self.kids = kids }
    private func choice(_ width: CGFloat?) -> _Node { kids.first { $0.size(_Proposal(w: nil, h: nil)).width <= (width ?? .infinity) + 0.5 } ?? kids[kids.count - 1] }
    override func size(_ p: _Proposal) -> CGSize { choice(p.w).size(p) }
    override func draw(_ r: CGRect, _ o: _SVG) { choice(r.width).draw(r, o) }
}
@MainActor public struct ScrollViewProxy { public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {} }
public struct ScrollViewReader<Content: View>: _Primitive { let content: (ScrollViewProxy) -> Content; public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) { self.content = content }; public func _nodes(_ e: _Env) -> [_Node] { content(ScrollViewProxy())._nodes(e) } }
public struct GeometryReader<Content: View>: _Primitive { let content: (GeometryProxy) -> Content; public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) { self.content = content }; public func _nodes(_ e: _Env) -> [_Node] { [_Lazy { s in _Runtime.scoped(e) { content(GeometryProxy(size: s))._nodes(e) } }] } }

public struct ProposedViewSize: Equatable, Sendable { public var width: CGFloat?, height: CGFloat?; public init(width: CGFloat?, height: CGFloat?) { self.width = width; self.height = height }; public init(_ size: CGSize) { width = size.width; height = size.height }; public static let unspecified = ProposedViewSize(width: nil, height: nil) }
final class _Placement { var frames: [CGRect]; init(_ n: Int) { frames = Array(repeating: .zero, count: n) } }
public struct LayoutSubview { let node: _Node, index: Int, placement: _Placement
    public func sizeThatFits(_ p: ProposedViewSize) -> CGSize { MainActor.assumeIsolated { node.size(_Proposal(w: p.width, h: p.height)) } }
    public func place(at position: CGPoint, anchor: UnitPoint = .center, proposal: ProposedViewSize) { placement.frames[index] = CGRect(origin: position, size: sizeThatFits(proposal)) } }
public struct LayoutSubviews: RandomAccessCollection { let list: [LayoutSubview]; public var startIndex: Int { 0 }; public var endIndex: Int { list.count }; public subscript(i: Int) -> LayoutSubview { list[i] } }
@preconcurrency public protocol Layout: Sendable {
    associatedtype Cache = Void
    typealias Subviews = LayoutSubviews
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache)
}
@MainActor final class _LayoutNode<L: Layout>: _Node where L.Cache == Void {
    let layout: L, kids: [_Node]
    init(_ l: L, _ k: [_Node]) { layout = l; kids = k }
    private func subs(_ p: _Placement) -> LayoutSubviews { LayoutSubviews(list: kids.enumerated().map { LayoutSubview(node: $1, index: $0, placement: p) }) }
    override func size(_ p: _Proposal) -> CGSize { var c: Void = (); return layout.sizeThatFits(proposal: ProposedViewSize(width: p.w, height: p.h), subviews: subs(_Placement(kids.count)), cache: &c) }
    override func draw(_ r: CGRect, _ o: _SVG) { var c: Void = (); let p = _Placement(kids.count); layout.placeSubviews(in: r, proposal: ProposedViewSize(r.size), subviews: subs(p), cache: &c); for (k, f) in zip(kids, p.frames) { k.draw(f, o) } }
}
extension Layout where Cache == Void { @MainActor public func callAsFunction<V: View>(@ViewBuilder _ content: () -> V) -> some View { let v = content(); return AnyView { e in [_LayoutNode(self, v._nodes(e))] } } }

public struct GraphicsContext {
    public struct Shading { let color: Color; public static func color(_ color: Color) -> Shading { Shading(color: color) } }
    let svg: _SVG, env: _Env; var ops = "", scale: CGFloat = 1
    private func emit(_ s: String) { MainActor.assumeIsolated { svg.add(ops.isEmpty ? s : "<g transform=\"\(ops)\">\(s)</g>") } }
    private func paint(_ c: Color, _ k: String) -> String { MainActor.assumeIsolated { c._paint(k, env) } }
    public func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) { emit("<path d=\"\(path.fine(scale))\" \(paint(shading.color, "fill"))\(style.eo ? " fill-rule=\"evenodd\"" : "")/>") }
    public func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) { emit("<path d=\"\(path.fine(scale))\" fill=\"none\" \(paint(shading.color, "stroke")) \(style.svg)/>") }
    public func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) { stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth)) }
    public mutating func translateBy(x: CGFloat, y: CGFloat) { ops += " translate(\(String(format: "%.4f %.4f", Double(x), Double(y))))" }
    public mutating func scaleBy(x: CGFloat, y: CGFloat) { ops += " scale(\(String(format: "%.5f %.5f", Double(x), Double(y))))"; scale *= x }
}
extension Path {
    /// Mehr Nachkommastellen, wenn stark vergrößert wird (Figur in Metern).
    func fine(_ scale: CGFloat) -> String {
        guard scale > 20 else { return svg }
        func p(_ c: CGPoint) -> String { String(format: "%.4f %.4f", Double(c.x), Double(c.y)) }
        return els.map { switch $0 { case let .move(a): "M" + p(a); case let .line(a): "L" + p(a); case let .curve(a, b, c): "C" + p(a) + " " + p(b) + " " + p(c); case .close: "Z" } }.joined()
    }
}
public struct Canvas: _Primitive {
    let render: (inout GraphicsContext, CGSize) -> Void
    public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) { render = renderer }
    public func _nodes(_ e: _Env) -> [_Node] {
        let base = _Space(0)
        return [_Wrap(base, size: { _, p in CGSize(width: p.w ?? 10, height: p.h ?? 10) }, draw: { _, r, o in
            var c = GraphicsContext(svg: o, env: e)
            c.translateBy(x: r.minX, y: r.minY)
            render(&c, r.size)
        })]
    }
}

// MARK: Zustand

final class _Storage<Value> { var value: Value; init(_ v: Value) { value = v } }
final class _Box<Value> { var storage: _Storage<Value>; init(_ v: Value) { storage = _Storage(v) } }
@MainActor protocol _StateBinding { func _bind(_ key: String) }
@MainActor protocol _EnvBinding { func _bindEnv(_ e: _Env) }

@propertyWrapper public struct State<Value>: _StateBinding {
    let box: _Box<Value>
    public init(wrappedValue value: Value) { box = _Box(value) }
    public init(initialValue value: Value) { box = _Box(value) }
    public var wrappedValue: Value { get { box.storage.value } nonmutating set { box.storage.value = newValue } }
    public var projectedValue: Binding<Value> { Binding(get: { box.storage.value }, set: { box.storage.value = $0 }) }
    func _bind(_ key: String) { if let old = _Runtime.state[key] as? _Storage<Value> { box.storage = old } else { _Runtime.state[key] = box.storage } }
}
extension State where Value: ExpressibleByNilLiteral { public init() { self.init(wrappedValue: nil) } }
@propertyWrapper @dynamicMemberLookup public struct Binding<Value> {
    let get: () -> Value, set: (Value) -> Void
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) { self.get = get; self.set = set }
    public static func constant(_ value: Value) -> Binding<Value> { Binding(get: { value }, set: { _ in }) }
    public var wrappedValue: Value { get { get() } nonmutating set { set(newValue) } }
    public var projectedValue: Binding<Value> { self }
    public init(projectedValue: Binding<Value>) { self = projectedValue }
    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> { Binding<Subject>(get: { get()[keyPath: keyPath] }, set: { var v = get(); v[keyPath: keyPath] = $0; set(v) }) }
}
extension Binding: Identifiable where Value: Identifiable { public var id: Value.ID { wrappedValue.id } }
extension Binding: Sequence where Value: MutableCollection { public typealias Element = Binding<Value.Element>; public typealias Iterator = IndexingIterator<Binding<Value>>; public typealias SubSequence = Slice<Binding<Value>> }
extension Binding: Collection where Value: MutableCollection {
    public typealias Index = Value.Index
    public typealias Indices = Value.Indices
    public var startIndex: Value.Index { wrappedValue.startIndex }
    public var endIndex: Value.Index { wrappedValue.endIndex }
    public var indices: Value.Indices { wrappedValue.indices }
    public func index(after i: Value.Index) -> Value.Index { wrappedValue.index(after: i) }
    public subscript(position: Value.Index) -> Binding<Value.Element> { Binding<Value.Element>(get: { wrappedValue[position] }, set: { var v = wrappedValue; v[position] = $0; wrappedValue = v }) }
}
extension Binding: BidirectionalCollection where Value: BidirectionalCollection & MutableCollection { public func index(before i: Value.Index) -> Value.Index { wrappedValue.index(before: i) } }
extension Binding: RandomAccessCollection where Value: MutableCollection & RandomAccessCollection {}
@propertyWrapper @dynamicMemberLookup public struct Bindable<Value> {
    let object: Value
    init(object: Value) { self.object = object }
    public var wrappedValue: Value { get { object } nonmutating set {} }
    public var projectedValue: Bindable<Value> { self }
}
extension Bindable where Value: AnyObject & Observable {
    public init(wrappedValue: Value) { self.init(object: wrappedValue) }
    public init(_ value: Value) { self.init(object: value) }
    public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> { Binding(get: { object[keyPath: keyPath] }, set: { object[keyPath: keyPath] = $0 }) }
}
@propertyWrapper public struct Environment<Value>: _EnvBinding {
    final class Slot { var value: Value? }
    let slot = Slot(), read: @MainActor (_Env) -> Value?
    init(read: @escaping @MainActor (_Env) -> Value?) { self.read = read }
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) { read = { $0.values[keyPath: keyPath] } }
    public var wrappedValue: Value { slot.value ?? MainActor.assumeIsolated { read(_Runtime.env)! } }
    func _bindEnv(_ e: _Env) { slot.value = read(e) }
}
extension Environment where Value: AnyObject & Observable { public init(_ type: Value.Type) { self.init(read: { $0.objects[ObjectIdentifier(type)] as? Value }) } }
@propertyWrapper public struct AppStorage<Value> { let box: _Box<Value>; init(_ v: Value) { box = _Box(v) }; public var wrappedValue: Value { get { box.storage.value } nonmutating set { box.storage.value = newValue } }; public var projectedValue: Binding<Value> { Binding(get: { box.storage.value }, set: { box.storage.value = $0 }) } }
extension AppStorage where Value == Bool { public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) { self.init(wrappedValue) } }
@propertyWrapper public struct FocusState<Value: Hashable> {
    let box: _Box<Value>
    @propertyWrapper public struct Binding { let box: _Box<Value>; init(box: _Box<Value>) { self.box = box }; public var wrappedValue: Value { get { box.storage.value } nonmutating set { box.storage.value = newValue } }; public var projectedValue: Binding { self } }
    public init() where Value == Bool { box = _Box(false) }
    public init<T: Hashable>() where Value == T? { box = _Box(nil) }
    public var wrappedValue: Value { get { box.storage.value } nonmutating set { box.storage.value = newValue } }
    public var projectedValue: FocusState<Value>.Binding { Binding(box: box) }
}
public struct SubmitLabel: Sendable { public static let done = SubmitLabel(), next = SubmitLabel(), search = SubmitLabel(), `return` = SubmitLabel() }
@MainActor public struct DismissAction { public func callAsFunction() {} }
public enum ScenePhase: Comparable, Sendable { case background, inactive, active }
public enum DynamicTypeSize: Hashable, Comparable, CaseIterable, Sendable { case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge, accessibility1, accessibility2, accessibility3, accessibility4, accessibility5; public var isAccessibilitySize: Bool { self >= .accessibility1 } }
extension UIContentSizeCategory { public init(_ size: DynamicTypeSize?) { self.init() } }
public enum ColorScheme: CaseIterable, Sendable { case light, dark }
public enum EditMode: Sendable { case inactive, transient, active }
public struct EnvironmentValues {
    public var scenePhase = ScenePhase.active
    @MainActor static let _dismiss = DismissAction()
    public var dismiss: DismissAction { MainActor.assumeIsolated { Self._dismiss } }
    public var accessibilityReduceMotion: Bool { false }
    public var isEnabled = true
    public var editMode: Binding<EditMode>?
    public var calendar = Calendar.current
    public var locale = Locale.current
    public var colorScheme = ColorScheme.light
    public var dynamicTypeSize = DynamicTypeSize.large
    public var displayScale: CGFloat = 3
    public init() {}
}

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
