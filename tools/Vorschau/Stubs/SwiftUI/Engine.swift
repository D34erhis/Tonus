import Foundation

// Kleine Nachbildung des Layoutsystems: Vorschlag, Größe, Platzierung. Zeichnet nach SVG.

public struct _Proposal { public var w: CGFloat?, h: CGFloat?; public init(w: CGFloat?, h: CGFloat?) { self.w = w; self.h = h } }

@MainActor open class _Node {
    public init() {}
    open func size(_ p: _Proposal) -> CGSize { .zero }
    open func draw(_ r: CGRect, _ o: _SVG) {}
    open var isSpacer: Bool { false }
    open func baseline(_ size: CGSize) -> CGFloat { size.height }
    /// Für `navigationTitle`, `toolbar` und Ähnliches, das ein Vorfahr auswertet.
    open var traits: _Traits { _Traits() }
}

public struct _Traits {
    public var title: String?, toolbar: [(place: Int, nodes: [_Node])] = [], tab: [_Node]?, tag: AnyHashable?, search: String?, hidesBar = false, inline = false, rowBackground: Color?
    mutating func merge(_ b: _Traits) {
        title = title ?? b.title; toolbar += b.toolbar; tab = tab ?? b.tab; tag = tag ?? b.tag; search = search ?? b.search; hidesBar = hidesBar || b.hidesBar; inline = inline || b.inline; rowBackground = rowBackground ?? b.rowBackground
    }
}

@MainActor public final class _SVG {
    public var out: [String] = []
    public var defs: [String] = []
    /// Unterhalb dieser Kante wird nichts mehr gezeichnet.
    public var bottom: CGFloat = .infinity
    var n = 0
    public init() {}
    public func add(_ s: String) { out.append(s) }
    /// Navigationsleisten berücksichtigen den oberen Rand selbst.
    func hasBar(_ nodes: [_Node]) -> Bool { nodes.contains { var n: _Node? = $0; while let w = n as? _Wrap { n = w.kid }; if n is _NavNode { return true }; if let s = n as? _Stack { return hasBar(s.kids) }; return false } }
    func clip(_ d: String) -> String { n += 1; defs.append("<clipPath id=\"c\(n)\"><path d=\"\(d)\"/></clipPath>"); return "c\(n)" }
}
public func _f(_ v: CGFloat) -> String { v.isFinite ? String(format: "%.2f", Double(v)) : "0" }

/// Umgebung, die an Kinder weitergereicht wird.
public struct _Env {
    public var values = EnvironmentValues()
    var font = Font.body, color: (any ShapeStyle)?, tint: Color?, lineLimit: Int?, align = TextAlignment.leading, minScale: CGFloat = 1, mono = false, weight: Font.Weight?
    var button: (@MainActor (ButtonStyleConfiguration, _Env) -> [_Node])?, label: (@MainActor (LabelStyleConfiguration, _Env) -> [_Node])?
    var path = "", objects: [ObjectIdentifier: AnyObject] = [:], strike = false, isForm = false, axis = 0, hidesLabel = false, segmented = false, imageScale: CGFloat = 1
    public var extra: [String: Any] = [:]
    public init() {}
    func at(_ s: String) -> _Env { var e = self; e.path += "/" + s; return e }
}

@MainActor public enum _Runtime {
    public static var env = _Env()
    static var state: [String: AnyObject] = [:]
    public static var actions: [String: @MainActor () async -> Void] = [:]
    static var ran: Set<String> = []
    public static var metrics: [String: [Character: CGFloat]] = [:]
    public static var icons: [String: String] = [:]
    /// Blätter und Vollbilder, deren Bindung gerade wahr ist.
    public static var presented: [(String, @MainActor (_Env) -> [_Node])] = []
    /// In waagerechten Listen behalten alle Inhalte ihre natürliche Breite.
    static var idealWidth = false
    public static func reset() { state = [:]; actions = [:]; ran = []; presented = [] }
    static func scoped<T>(_ e: _Env, _ work: () -> T) -> T { let old = env; env = e; defer { env = old }; return work() }

    static func bind(_ view: Any, _ e: _Env) {
        for (i, child) in Mirror(reflecting: view).children.enumerated() {
            if let s = child.value as? _StateBinding { s._bind(e.path + ".\(child.label ?? "")\(i)") }
            if let s = child.value as? _EnvBinding { s._bindEnv(e) }
        }
    }

    public static func measure(_ text: String, _ font: Font) -> CGFloat {
        let table = metrics[font.key] ?? metrics["n400"] ?? [:]
        var w: CGFloat = 0
        let digit = table["0"] ?? 0.6
        for ch in text { w += (font.mono && ch.isNumber) ? digit : (table[ch] ?? 0.58) }
        return w * font.points * (font.isWide ? 0.97 : 0.985)
    }

    /// Wertet einen Bildschirm aus, führt `onAppear` und `task` aus und wiederholt, bis nichts Neues dazukommt.
    public static func render<V: View>(_ make: @MainActor () -> V, env e: _Env, size: CGSize) async -> _SVG {
        reset()
        var nodes: [_Node] = []
        for _ in 0 ..< 6 {
            presented = []
            actions = [:]
            nodes = make()._nodes(e.at("root"))
            for p in presented { _ = p.1(e.at(p.0)) }
            let open = actions.filter { !ran.contains($0.key) }
            if open.isEmpty { break }
            for (key, work) in open.sorted(by: { $0.key < $1.key }) { ran.insert(key); await work() }
        }
        if let top = presented.last { nodes = top.1(e.at(top.0)) }
        let svg = _SVG()
        svg.bottom = size.height
        let root = _Stack(axis: 2, spacing: 0, alignment: .center, nodes)
        let top: CGFloat = svg.hasBar(nodes) ? 0 : 54
        root.draw(CGRect(x: 0, y: top, width: size.width, height: size.height - top), svg)
        return svg
    }
}

// MARK: Grundknoten

/// axis 0 = nebeneinander, 1 = untereinander, 2 = übereinander
@MainActor final class _Stack: _Node {
    let axis: Int, spacing: CGFloat, alignment: Alignment, kids: [_Node], vertical: VerticalAlignment
    init(axis: Int, spacing: CGFloat?, alignment: Alignment, vertical: VerticalAlignment = .center, _ kids: [_Node]) { self.axis = axis; self.spacing = spacing ?? 8; self.alignment = alignment; self.vertical = vertical; self.kids = kids }
    override var traits: _Traits { kids.reduce(into: _Traits()) { $0.merge($1.traits) } }

    private func sizes(_ p: _Proposal) -> [CGSize] {
        if axis == 2 { return kids.map { $0.size(p) } }
        let main = axis == 0 ? (_Runtime.idealWidth ? nil : p.w) : p.h
        func ask(_ n: _Node, _ m: CGFloat?) -> CGSize { n.size(axis == 0 ? _Proposal(w: m, h: p.h) : _Proposal(w: p.w, h: m)) }
        func length(_ s: CGSize) -> CGFloat { axis == 0 ? s.width : s.height }
        guard let total = main, total.isFinite else { return kids.map { ask($0, main) } }
        var result = [CGSize](repeating: .zero, count: kids.count)
        var left = max(0, total - spacing * CGFloat(max(0, kids.count - 1)))
        // Abstandhalter kommen zuletzt dran und reservieren vorher nur ihr Mindestmaß.
        let spacers = kids.indices.filter { kids[$0].isSpacer }
        left -= spacers.reduce(0) { $0 + length(ask(kids[$1], 0)) }
        let flex = kids.map { length(ask($0, 100_000)) - length(ask($0, 0)) }
        var open = kids.indices.filter { !kids[$0].isSpacer }.sorted { flex[$0] < flex[$1] }
        while !open.isEmpty {
            let i = open.removeFirst()
            let s = ask(kids[i], max(0, left / CGFloat(open.count + 1)))
            result[i] = s
            left -= length(s)
        }
        for (n, i) in spacers.enumerated() {
            let own = length(ask(kids[i], 0))
            let share = max(0, left) / CGFloat(spacers.count - n)
            result[i] = ask(kids[i], own + share)
            left -= share
        }
        return result
    }

    override func size(_ p: _Proposal) -> CGSize {
        let s = sizes(p)
        let gaps = spacing * CGFloat(max(0, kids.count - 1))
        switch axis {
        case 0: return CGSize(width: s.reduce(0) { $0 + $1.width } + gaps, height: height(s))
        case 1: return CGSize(width: s.map(\.width).max() ?? 0, height: s.reduce(0) { $0 + $1.height } + gaps)
        default: return CGSize(width: s.map(\.width).max() ?? 0, height: s.map(\.height).max() ?? 0)
        }
    }

    private func height(_ s: [CGSize]) -> CGFloat {
        guard vertical == .firstTextBaseline || vertical == .lastTextBaseline else { return s.map(\.height).max() ?? 0 }
        let above = zip(kids, s).map { $0.baseline($1) }.max() ?? 0, below = zip(kids, s).map { $1.height - $0.baseline($1) }.max() ?? 0
        return above + below
    }

    override func baseline(_ size: CGSize) -> CGFloat {
        let s = sizes(_Proposal(w: size.width, h: size.height))
        guard let first = kids.first, let fs = s.first else { return size.height }
        return axis == 1 ? first.baseline(fs) : zip(kids, s).map { $0.baseline($1) }.max() ?? size.height
    }

    override func draw(_ r: CGRect, _ o: _SVG) {
        var s = sizes(_Proposal(w: r.width, h: r.height))
        if axis != 2 {
            let ideal = sizes(axis == 0 ? _Proposal(w: nil, h: r.height) : _Proposal(w: r.width, h: nil)), gaps = spacing * CGFloat(max(0, kids.count - 1))
            if abs(ideal.reduce(gaps) { $0 + (axis == 0 ? $1.width : $1.height) } - (axis == 0 ? r.width : r.height)) < 1 { s = ideal }
        }
        var x = r.minX, y = r.minY
        let top = zip(kids, s).map { $0.baseline($1) }.max() ?? 0
        for (k, z) in zip(kids, s) {
            if axis == 1, y > o.bottom { return }
            switch axis {
            case 0:
                let dy = vertical == .firstTextBaseline || vertical == .lastTextBaseline ? top - k.baseline(z) : (vertical == .top ? 0 : (vertical == .bottom ? r.height - z.height : (r.height - z.height) / 2))
                k.draw(CGRect(x: x, y: r.minY + dy, width: z.width, height: z.height), o)
                x += z.width + spacing
            case 1:
                k.draw(CGRect(x: r.minX + (r.width - z.width) * alignment.fx, y: y, width: z.width, height: z.height), o)
                y += z.height + spacing
            default: k.draw(CGRect(x: r.minX + (r.width - z.width) * alignment.fx, y: r.minY + (r.height - z.height) * alignment.fy, width: z.width, height: z.height), o)
            }
        }
    }
}

@MainActor final class _Space: _Node {
    let min: CGFloat
    init(_ min: CGFloat) { self.min = min }
    override var isSpacer: Bool { true }
    override func size(_ p: _Proposal) -> CGSize { CGSize(width: max(min, p.w ?? min), height: max(min, p.h ?? min)) }
}

/// Umhüllt einen Knoten mit eigener Größen- und Zeichenregel.
@MainActor final class _Wrap: _Node {
    let kid: _Node
    var sizing: (@MainActor (_Node, _Proposal) -> CGSize)?
    var drawing: (@MainActor (_Node, CGRect, _SVG) -> Void)?
    var extra = _Traits()
    init(_ kid: _Node, size: (@MainActor (_Node, _Proposal) -> CGSize)? = nil, draw: (@MainActor (_Node, CGRect, _SVG) -> Void)? = nil) { self.kid = kid; sizing = size; drawing = draw }
    override var isSpacer: Bool { sizing == nil && kid.isSpacer }
    override var traits: _Traits { var t = extra; t.merge(kid.traits); return t }
    override func size(_ p: _Proposal) -> CGSize { sizing?(kid, p) ?? kid.size(p) }
    override func draw(_ r: CGRect, _ o: _SVG) { if let drawing { drawing(kid, r, o) } else { kid.draw(r, o) } }
    override func baseline(_ size: CGSize) -> CGFloat { sizing == nil ? kid.baseline(size) : { let k = kid.size(_Proposal(w: size.width, h: size.height)); return (size.height - k.height) / 2 + kid.baseline(k) }() }
}

@MainActor final class _ShapeNode: _Node {
    let path: @MainActor (CGRect) -> Path, style: any ShapeStyle, line: StrokeStyle?, inset: CGFloat, eo: Bool, env: _Env
    init(path: @escaping @MainActor (CGRect) -> Path, style: any ShapeStyle, line: StrokeStyle?, inset: CGFloat = 0, eo: Bool = false, env: _Env) { self.path = path; self.style = style; self.line = line; self.inset = inset; self.eo = eo; self.env = env }
    override func size(_ p: _Proposal) -> CGSize { CGSize(width: p.w ?? 10, height: p.h ?? 10) }
    override func draw(_ r: CGRect, _ o: _SVG) {
        // Formen rechnen wie in SwiftUI in eigenen Koordinaten ab null.
        let d = path(CGRect(x: inset, y: inset, width: max(0, r.width - inset * 2), height: max(0, r.height - inset * 2))).applying(CGAffineTransform(translationX: r.minX, y: r.minY)).svg
        if let line { o.add("<path d=\"\(d)\" fill=\"none\" \(style._paint("stroke", env)) \(line.svg)/>") } else { o.add("<path d=\"\(d)\" \(style._paint("fill", env))\(eo ? " fill-rule=\"evenodd\"" : "")/>") }
    }
}

@MainActor final class _TextNode: _Node {
    let text: String, font: Font, env: _Env
    init(_ text: String, _ env: _Env) {
        var font = env.font
        if env.mono { font.mono = true }
        if let w = env.weight { font = font.weight(w) }
        self.text = text; self.font = font; self.env = env
    }

    private var lineHeight: CGFloat { (font.points * 1.21).rounded(.up) }

    private func lines(_ width: CGFloat?, _ font: Font) -> [String] {
        var result: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            guard let width, width.isFinite else { result.append(paragraph); continue }
            var line = ""
            for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
                let next = line.isEmpty ? String(word) : line + " " + word
                if _Runtime.measure(next, font) <= width + 0.5 || line.isEmpty { line = next } else { result.append(line); line = String(word) }
            }
            result.append(line)
        }
        if let limit = env.lineLimit, result.count > limit {
            result = Array(result.prefix(limit))
            if let width, var last = result.last { while !last.isEmpty, _Runtime.measure(last + "…", font) > width { last.removeLast() }; result[result.count - 1] = last + "…" }
        }
        return result
    }

    /// Verkleinerte Schrift, falls `minimumScaleFactor` das zulässt.
    private func fitted(_ width: CGFloat?) -> Font {
        guard env.minScale < 1, let width, width.isFinite, width > 0 else { return font }
        var f = font
        while f.points > font.points * env.minScale {
            let natural = text.components(separatedBy: "\n").map { _Runtime.measure($0, f) }.max() ?? 0
            if natural <= width * CGFloat(env.lineLimit ?? 1) { break }
            f.points -= 0.5
        }
        return f
    }

    override func size(_ p: _Proposal) -> CGSize {
        let f = fitted(p.w), l = lines(p.w, f)
        return CGSize(width: (l.map { _Runtime.measure($0, f) }.max() ?? 0).rounded(.up), height: CGFloat(l.count) * lineHeight)
    }

    override func baseline(_ size: CGSize) -> CGFloat { font.points * 0.95 }

    override func draw(_ r: CGRect, _ o: _SVG) {
        let f = fitted(r.width)
        for (i, line) in lines(r.width, f).enumerated() where !line.isEmpty {
            let w = _Runtime.measure(line, f)
            let x = env.align == .leading ? r.minX : (env.align == .center ? r.midX - w / 2 : r.maxX - w)
            let y = r.minY + CGFloat(i) * lineHeight + font.points * 0.95 - (font.points - f.points) * 0.3
            let safe = line.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            let style: any ShapeStyle = env.color ?? Color._label
            o.add("<text x=\"\(_f(x))\" y=\"\(_f(y))\" font-family=\"\(f.isWide ? "Prev Wide" : "Prev Text")\" font-weight=\"\(f.svgWeight)\" font-size=\"\(_f(f.points))\" textLength=\"\(_f(w))\" lengthAdjust=\"spacing\" \(style._paint("fill", env))>\(safe)</text>")
            if env.strike { o.add("<path d=\"M\(_f(x)) \(_f(y - f.points * 0.3))h\(_f(w))\" stroke-width=\"1\" \(style._paint("stroke", env))/>") }
        }
    }
}

@MainActor final class _IconNode: _Node {
    let name: String, env: _Env, fixed: CGFloat?
    var side: CGFloat { fixed ?? (env.font.points * 1.22 * env.imageScale).rounded() }
    init(_ name: String, _ env: _Env, fixed: CGFloat? = nil) { self.name = name; self.env = env; self.fixed = fixed }
    override func size(_ p: _Proposal) -> CGSize { CGSize(width: side, height: side) }
    override func baseline(_ size: CGSize) -> CGFloat { side * 0.82 }
    override func draw(_ r: CGRect, _ o: _SVG) {
        let style: any ShapeStyle = env.color ?? env.tint ?? Color._label
        let key = name.replacingOccurrences(of: ".fill", with: "")
        let body = _Runtime.icons[name] ?? _Runtime.icons[key] ?? "<circle cx=\"12\" cy=\"12\" r=\"9\"/>"
        let s = min(r.width, r.height) / 24
        let filled = name.hasSuffix(".fill")
        let weight = fixed != nil ? 1.75 : (env.font.weight.value ?? 400) >= 600 || env.weight != nil ? 2.6 : 1.9
        o.add("<g transform=\"translate(\(_f(r.midX - 12 * s)) \(_f(r.midY - 12 * s))) scale(\(_f(s)))\" \(filled ? style._paint("fill", env) : "fill=\"none\"") \(style._paint("stroke", env)) stroke-width=\"\(weight)\" stroke-linecap=\"round\" stroke-linejoin=\"round\">\(body)</g>")
    }
}

/// Zugang für andere Ersatzmodule (Charts).
@MainActor public func _drawing(_ size: @escaping @MainActor (_Proposal) -> CGSize, _ draw: @escaping @MainActor (CGRect, _SVG) -> Void) -> _Node { _Wrap(_Space(0), size: { _, p in size(p) }, draw: { _, r, o in draw(r, o) }) }
@MainActor public func _text(_ s: String, _ font: Font, _ color: any ShapeStyle, _ e: _Env) -> _Node { var i = e; i.font = font; i.color = color; return _TextNode(s, i) }
extension View {
    public func _setting(_ key: String, _ value: Any) -> AnyView { _env { $0.extra[key] = value } }
    public func _single(_ e: _Env) -> _Node { _Stack(axis: 1, spacing: 0, alignment: .center, _nodes(e)) }
}

extension _Env { public mutating func tintForPreview(_ c: Color) { tint = c } }
extension _Env { public mutating func setObject<T: AnyObject>(_ o: T) { objects[ObjectIdentifier(T.self)] = o } }
