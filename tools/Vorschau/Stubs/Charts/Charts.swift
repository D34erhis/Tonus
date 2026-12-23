@_exported import SwiftUI

public enum _V: Hashable { case s(String), n(Double), d(Date)
    var number: Double { switch self { case .s: 0; case let .n(v): v; case let .d(v): v.timeIntervalSince1970 } } }
public protocol Plottable { var _v: _V { get } }
extension String: Plottable { public var _v: _V { .s(self) } }
extension Double: Plottable { public var _v: _V { .n(self) } }
extension Int: Plottable { public var _v: _V { .n(Double(self)) } }
extension Date: Plottable { public var _v: _V { .d(self) } }
public struct PlottableValue<Value: Plottable> { let v: Value; public static func value(_ labelKey: LocalizedStringKey, _ value: Value) -> PlottableValue<Value> { PlottableValue(v: value) } }

public struct _Mark { enum Kind { case bar(Double), line, point, ruleY, ruleX }; var kind: Kind, x: _V? = nil, y: Double? = nil, color: any ShapeStyle = Color.blue, radius: CGFloat = 0, line = StrokeStyle(lineWidth: 2), symbol: (@MainActor (_Env) -> _Node)? = nil, note: (@MainActor (_Env) -> _Node)? = nil }
@MainActor @preconcurrency public protocol ChartContent { associatedtype Body: ChartContent; @ChartContentBuilder var body: Body { get }; func _marks() -> [_Mark] }
extension ChartContent { public func _marks() -> [_Mark] { body._marks() } }
extension Never: ChartContent { public func _marks() -> [_Mark] { [] } }
extension Optional: ChartContent where Wrapped: ChartContent { public var body: Never { fatalError() }; public func _marks() -> [_Mark] { map { $0._marks() } ?? [] } }
extension _ConditionalContent: ChartContent where A: ChartContent, B: ChartContent { public var body: Never { fatalError() }; public func _marks() -> [_Mark] { switch self { case let .a(v): v._marks(); case let .b(v): v._marks() } } }
public struct _M: ChartContent { let list: [_Mark]; public var body: Never { fatalError() }; public func _marks() -> [_Mark] { list } }
@MainActor @resultBuilder public enum ChartContentBuilder {
    public static func buildExpression<C: ChartContent>(_ content: C) -> C { content }
    public static func buildBlock<C: ChartContent>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: ChartContent>(_ content: repeat each C) -> _M { var l: [_Mark] = []; func add<V: ChartContent>(_ v: V) { l += v._marks() }; repeat add(each content); return _M(list: l) }
    public static func buildIf<C: ChartContent>(_ content: C?) -> C? { content }
    public static func buildEither<A: ChartContent, B: ChartContent>(first: A) -> _ConditionalContent<A, B> { .a(first) }
    public static func buildEither<A: ChartContent, B: ChartContent>(second: B) -> _ConditionalContent<A, B> { .b(second) }
}
extension ForEach: ChartContent where Content: ChartContent {
    public var body: Never { fatalError() }
    public func _marks() -> [_Mark] { _items.flatMap { _make($0.1)._marks() } }
    public init(_ data: Data, @ChartContentBuilder content: @escaping (Data.Element) -> Content) where Data.Element: Identifiable, ID == Data.Element.ID { self.init(_chart: data.map { ("\($0.id)", $0) }, content) }
}
public struct MarkDimension { let r: Double; public static let automatic = MarkDimension(r: 0.7); public static func ratio(_ r: CGFloat) -> MarkDimension { MarkDimension(r: Double(r)) }; public static func fixed(_ r: CGFloat) -> MarkDimension { MarkDimension(r: 0.5) } }
public struct BarMark: ChartContent { let m: _Mark; public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, width: MarkDimension = .automatic, height: MarkDimension = .automatic) { m = _Mark(kind: .bar(width.r), x: x.v._v, y: y.v._v.number) }; public var body: Never { fatalError() }; public func _marks() -> [_Mark] { [m] } }
public struct LineMark: ChartContent { let m: _Mark; public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) { m = _Mark(kind: .line, x: x.v._v, y: y.v._v.number) }; public var body: Never { fatalError() }; public func _marks() -> [_Mark] { [m] } }
public struct PointMark: ChartContent { let m: _Mark; public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) { m = _Mark(kind: .point, x: x.v._v, y: y.v._v.number) }; public var body: Never { fatalError() }; public func _marks() -> [_Mark] { [m] } }
public struct RuleMark: ChartContent {
    let m: _Mark
    public init<Y: Plottable>(xStart: CGFloat? = nil, xEnd: CGFloat? = nil, y: PlottableValue<Y>) { m = _Mark(kind: .ruleY, y: y.v._v.number) }
    public init<X: Plottable>(x: PlottableValue<X>, yStart: CGFloat? = nil, yEnd: CGFloat? = nil) { m = _Mark(kind: .ruleX, x: x.v._v) }
    public var body: Never { fatalError() }
    public func _marks() -> [_Mark] { [m] }
}
public struct InterpolationMethod: Sendable { public static let monotone = InterpolationMethod(), linear = InterpolationMethod() }
public struct AnnotationPosition: Sendable { public static let automatic = AnnotationPosition(), top = AnnotationPosition(), overlay = AnnotationPosition() }
extension ChartContent {
    private func with(_ c: (inout _Mark) -> Void) -> _M { _M(list: _marks().map { var m = $0; c(&m); return m }) }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some ChartContent { with { $0.color = style } }
    public func opacity(_ o: Double) -> some ChartContent { with { _ in } }
    public func cornerRadius(_ radius: CGFloat, style: RoundedCornerStyle = .continuous) -> some ChartContent { with { $0.radius = radius } }
    public func lineStyle(_ style: StrokeStyle) -> some ChartContent { with { $0.line = style } }
    public func interpolationMethod(_ method: InterpolationMethod) -> some ChartContent { with { _ in } }
    public func symbol<V: View>(@ViewBuilder symbol: () -> V) -> some ChartContent { let v = symbol(); return with { $0.symbol = { v._single($0) } } }
    public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) -> some ChartContent { let v = content(); return with { $0.note = { v._single($0) } } }
    public func accessibilityLabel(_ label: LocalizedStringKey) -> some ChartContent { with { _ in } }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> some ChartContent { with { _ in } }
    public func accessibilityValue(_ value: LocalizedStringKey) -> some ChartContent { with { _ in } }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S) -> some ChartContent { with { _ in } }
}

public struct Chart<Content: ChartContent>: View {
    let c: Content
    public init(@ChartContentBuilder content: () -> Content) { c = content() }
    public var body: Never { fatalError() }
    public func _nodes(_ e: _Env) -> [_Node] { [_drawing({ CGSize(width: $0.w ?? 300, height: $0.h ?? 200) }) { draw($0, $1, e) }] }

    private func draw(_ r: CGRect, _ o: _SVG, _ e: _Env) {
        let marks = c._marks()
        let values = marks.compactMap(\.y)
        var low = 0.0, high = max(values.max() ?? 1, 0.0001)
        if let d = e.extra["yDomain"] as? ClosedRange<Double> { low = d.lowerBound; high = d.upperBound }
        // Runde Schritte wie im System
        let count = Double(((e.extra["yAxis"] as? _Axis)?.count) ?? 4), raw = (high - low) / count, mag = pow(10, floor(log10(raw)))
        let step = [1, 2, 2.5, 5, 10].map { $0 * mag }.first { $0 >= raw * 0.8 } ?? raw
        if e.extra["yDomain"] == nil { high = (high / step).rounded(.up) * step }
        let plot = CGRect(x: r.minX, y: r.minY + 6, width: r.width - 34, height: r.height - 26)
        func y(_ v: Double) -> CGFloat { plot.maxY - plot.height * CGFloat((v - low) / max(high - low, 1e-9)) }
        var categories: [String] = []
        for m in marks { if case let .s(k)? = m.x, !categories.contains(k) { categories.append(k) } }
        let numbers = marks.compactMap { m -> Double? in if case .s? = m.x { nil } else { m.x?.number } }
        let x0 = numbers.min() ?? 0, x1 = max(numbers.max() ?? 1, x0 + 1)
        let slot = plot.width / CGFloat(max(1, categories.count))
        func x(_ v: _V) -> CGFloat { if case let .s(k) = v { return plot.minX + slot * (CGFloat(categories.firstIndex(of: k) ?? 0) + 0.5) }; return plot.minX + 6 + (plot.width - 12) * CGFloat((v.number - x0) / (x1 - x0)) }
        var tick = (low / step).rounded(.up) * step
        while tick <= high + step * 0.01 {
            o.add("<path d=\"M\(_f(plot.minX)) \(_f(y(tick)))h\(_f(plot.width))\" stroke=\"#8887\" stroke-width=\"0.5\"/>")
            let label = _text(tick >= 10_000 ? "\(Int(tick / 1000)) Tsd." : (tick.rounded() == tick ? "\(Int(tick))" : String(format: "%.1f", tick).replacingOccurrences(of: ".", with: ",")), .caption2, Color.secondary, e), s = label.size(_Proposal(w: nil, h: nil))
            label.draw(CGRect(x: plot.maxX + 5, y: y(tick) - s.height / 2, width: s.width, height: s.height), o)
            tick += step
        }
        var path = Path(), started = false, lineMark: _Mark?
        for m in marks {
            switch m.kind {
            case let .bar(ratio):
                guard let v = m.y, v > 0, let mx = m.x else { continue }
                let w = slot * CGFloat(ratio), rect = CGRect(x: x(mx) - w / 2, y: y(v), width: w, height: plot.maxY - y(v))
                o.add("<path d=\"\(Path(roundedRect: rect, cornerRadius: m.radius).svg)\" \(m.color._paint("fill", e))/>")
            case .line:
                let p = CGPoint(x: x(m.x!), y: y(m.y!))
                if started { path.addLine(to: p) } else { path.move(to: p); started = true }
                lineMark = m
            case .point:
                if let n = m.symbol?(e) { let s = n.size(_Proposal(w: nil, h: nil)); n.draw(CGRect(x: x(m.x!) - s.width / 2, y: y(m.y!) - s.height / 2, width: s.width, height: s.height), o) }
            case .ruleY:
                o.add("<path d=\"M\(_f(plot.minX)) \(_f(y(m.y!)))h\(_f(plot.width))\" fill=\"none\" \(m.color._paint("stroke", e)) stroke-width=\"1\" stroke-dasharray=\"3 4\"/>")
                if let n = m.note?(e) { let s = n.size(_Proposal(w: nil, h: nil)); n.draw(CGRect(x: plot.maxX - s.width, y: y(m.y!) - s.height - 2, width: s.width, height: s.height), o) }
            case .ruleX: o.add("<path d=\"M\(_f(x(m.x!))) \(_f(plot.minY))v\(_f(plot.height))\" \(m.color._paint("stroke", e))/>")
            }
        }
        if let m = lineMark { o.add("<path d=\"\(path.svg)\" fill=\"none\" \(m.color._paint("stroke", e)) stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>") }
        guard let axis = e.extra["xAxis"] as? _Axis else { return }
        let positions: [_V] = categories.isEmpty ? (0 ..< 4).map { .d(Date(timeIntervalSince1970: x0 + (x1 - x0) * Double($0) / 3)) } : categories.map { .s($0) }
        for (i, v) in positions.enumerated() {
            guard let n = axis.make(AxisValue(v: v, index: i), e) else { continue }
            let s = n.size(_Proposal(w: nil, h: nil))
            n.draw(CGRect(x: max(plot.minX, min(plot.maxX - s.width, x(v) - s.width / 2)), y: plot.maxY + 5, width: s.width, height: s.height), o)
        }
    }
}

public struct _Axis { let count: Int?; let make: @MainActor (AxisValue, _Env) -> _Node? }
@MainActor @preconcurrency public protocol AxisContent { var _axis: _Axis { get } }
@MainActor @preconcurrency public protocol AxisMark { func _label(_ e: _Env) -> _Node? }
extension Optional: AxisMark where Wrapped: AxisMark { public func _label(_ e: _Env) -> _Node? { flatMap { $0._label(e) } } }
public struct _AM: AxisMark { let make: @MainActor (_Env) -> _Node?; public func _label(_ e: _Env) -> _Node? { make(e) } }
@MainActor @resultBuilder public enum AxisMarkBuilder {
    public static func buildExpression<C: AxisMark>(_ content: C) -> C { content }
    public static func buildBlock<C: AxisMark>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: AxisMark>(_ content: repeat each C) -> _AM { var l: [_AM] = []; func add<V: AxisMark>(_ v: V) { l.append(_AM { v._label($0) }) }; repeat add(each content); let all = l; return _AM { e in all.lazy.compactMap { $0._label(e) }.first } }
    public static func buildIf<C: AxisMark>(_ content: C?) -> C? { content }
}
@MainActor @resultBuilder public enum AxisContentBuilder { public static func buildBlock<C: AxisContent>(_ content: C) -> C { content } }
public struct AxisMarkPosition: Sendable { public static let automatic = AxisMarkPosition(), leading = AxisMarkPosition(), trailing = AxisMarkPosition(), bottom = AxisMarkPosition() }
public protocol PositionScaleRange {}
public struct PlotDimensionScaleRange: PositionScaleRange {}
extension PositionScaleRange where Self == PlotDimensionScaleRange { public static func plotDimension(padding: CGFloat) -> PlotDimensionScaleRange { PlotDimensionScaleRange() }; public static func plotDimension(startPadding: CGFloat = 0, endPadding: CGFloat = 0) -> PlotDimensionScaleRange { PlotDimensionScaleRange() } }
public struct AxisMarkPreset: Sendable { public static let automatic = AxisMarkPreset() }
public struct AxisMarkValues: Sendable { let n: Int?; public static let automatic = AxisMarkValues(n: nil); public static func automatic(desiredCount: Int? = nil, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil) -> AxisMarkValues { AxisMarkValues(n: desiredCount) } }
public struct AxisValue { let v: _V; public let index: Int; public func `as`<P: Plottable>(_ type: P.Type) -> P? { switch v { case let .s(s): s as? P; case let .n(n): n as? P; case let .d(d): d as? P } } }
public struct AxisMarks<Content: AxisMark>: AxisContent { public let _axis: _Axis; public init(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic, @AxisMarkBuilder content: @escaping (AxisValue) -> Content) { _axis = _Axis(count: values.n) { v, e in content(v)._label(e) } } }
extension AxisMarks { public init<V: Plottable>(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: [V], @AxisMarkBuilder content: @escaping (AxisValue) -> Content) { _axis = _Axis(count: values.count) { v, e in content(v)._label(e) } } }
public struct AxisGridLine: AxisMark { public init(centered: Bool? = nil, stroke: StrokeStyle? = nil) {}; public func _label(_ e: _Env) -> _Node? { nil } }
public struct AxisValueLabel<Content: View>: AxisMark { let make: (@MainActor (_Env) -> _Node)?; public init(centered: Bool? = nil, anchor: UnitPoint? = nil, @ViewBuilder content: () -> Content) { let c = content(); make = { c._single($0) } }; public func _label(_ e: _Env) -> _Node? { make?(e) } }
extension AxisValueLabel where Content == Never { public init(centered: Bool? = nil, anchor: UnitPoint? = nil) { make = nil } }
extension AxisMark { public func font(_ font: Font?) -> some AxisMark { _AM { _label($0) } }; public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some AxisMark { _AM { _label($0) } } }
extension View {
    public func chartXAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { _setting("xAxis", content()._axis) }
    public func chartYAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { _setting("yAxis", content()._axis) }
    public func chartXSelection<P: Plottable>(value: Binding<P?>) -> some View { self }
    public func chartYScale<P: Plottable & Comparable>(domain: ClosedRange<P>) -> some View { _setting("yDomain", domain) }
    public func chartXScale<R: PositionScaleRange>(range: R) -> some View { self }
}
