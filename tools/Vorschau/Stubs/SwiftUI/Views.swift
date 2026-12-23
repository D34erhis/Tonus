// MARK: Container

@MainActor private func stack(_ axis: Int, _ spacing: CGFloat?, _ a: Alignment, _ v: VerticalAlignment = .center, _ e: _Env, _ make: (_Env) -> [_Node]) -> [_Node] {
    var inner = e; inner.axis = axis
    return [_Stack(axis: axis, spacing: axis == 2 ? 0 : spacing, alignment: a, vertical: v, make(inner))]
}
public struct VStack<Content: View>: _Primitive { let a: HorizontalAlignment, s: CGFloat?, c: Content; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { a = alignment; s = spacing; c = content() }; public func _nodes(_ e: _Env) -> [_Node] { stack(1, s, Alignment(fx: a.fx, fy: 0), .center, e) { c._nodes($0) } } }
public struct HStack<Content: View>: _Primitive { let a: VerticalAlignment, s: CGFloat?, c: Content; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { a = alignment; s = spacing; c = content() }; public func _nodes(_ e: _Env) -> [_Node] { stack(0, s, .center, a, e) { c._nodes($0) } } }
public struct ZStack<Content: View>: _Primitive { let a: Alignment, c: Content; public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) { a = alignment; c = content() }; public func _nodes(_ e: _Env) -> [_Node] { stack(2, 0, a, .center, e) { c._nodes($0) } } }
public struct LazyVStack<Content: View>: _Primitive { let a: HorizontalAlignment, s: CGFloat?, c: Content; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: Int = 0, @ViewBuilder content: () -> Content) { a = alignment; s = spacing; c = content() }; public func _nodes(_ e: _Env) -> [_Node] { stack(1, s, Alignment(fx: a.fx, fy: 0), .center, e) { c._nodes($0) } } }
public struct Group<Content> { let c: Content }
extension Group: View where Content: View { public init(@ViewBuilder content: () -> Content) { c = content() }; public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { c._nodes(e) } }
public struct Spacer: _Primitive { let m: CGFloat; public init(minLength: CGFloat? = nil) { m = minLength ?? 8 }; public func _nodes(_ e: _Env) -> [_Node] { [_AxisSpace(m, e.axis)] } }
@MainActor final class _AxisSpace: _Node {
    let m: CGFloat, axis: Int
    init(_ m: CGFloat, _ axis: Int) { self.m = m; self.axis = axis }
    override var isSpacer: Bool { true }
    override func size(_ p: _Proposal) -> CGSize { axis == 0 ? CGSize(width: max(m, p.w ?? m), height: 0) : CGSize(width: 0, height: max(m, p.h ?? m)) }
}
public struct ScrollView<Content: View>: _Primitive {
    let axes: Axis.Set, c: Content
    public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) { self.axes = axes; c = content() }
    public func _nodes(_ e: _Env) -> [_Node] {
        var inner = e; inner.axis = 1
        let kid = _Stack(axis: 1, spacing: 0, alignment: .center, c._nodes(inner))
        if axes.contains(.horizontal) {
            return [_Wrap(kid, size: { k, p in let s = k.size(_Proposal(w: nil, h: p.h)); return CGSize(width: p.w ?? s.width, height: s.height) }, draw: { k, r, o in
                let s = k.size(_Proposal(w: nil, h: r.height)), id = o.clip(Path(r.insetBy(dx: 0, dy: -20)).svg)
                _Runtime.idealWidth = true
                o.add("<g clip-path=\"url(#\(id))\">"); k.draw(CGRect(origin: r.origin, size: s), o); o.add("</g>")
                _Runtime.idealWidth = false
            })]
        }
        return [_Wrap(kid, size: { k, p in let s = k.size(_Proposal(w: p.w, h: nil)); return CGSize(width: p.w ?? s.width, height: p.h ?? s.height) }, draw: { k, r, o in
            let s = k.size(_Proposal(w: r.width, h: nil)), id = o.clip(Path(r).svg)
            o.add("<g clip-path=\"url(#\(id))\">"); k.draw(CGRect(x: r.minX + (r.width - s.width) / 2, y: r.minY, width: s.width, height: s.height), o); o.add("</g>")
        })]
    }
}
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content> { public let _items: [(String, Data.Element)], _make: (Data.Element) -> Content; public init(_chart items: [(String, Data.Element)], _ make: @escaping (Data.Element) -> Content) { _items = items; _make = make } }
extension ForEach: View where Content: View { public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { _items.flatMap { id, item in _make(item)._nodes(e.at(id)) } } }
extension ForEach where Content: View {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) { _items = data.map { ("\($0[keyPath: id])", $0) }; _make = content }
}
extension ForEach where ID == Data.Element.ID, Content: View, Data.Element: Identifiable {
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) { _items = data.map { ("\($0.id)", $0) }; _make = content }
}
extension ForEach where Data == Range<Int>, ID == Int, Content: View {
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) { _items = data.map { ("\($0)", $0) }; _make = content }
}
public struct IdentifiedBindings<C: RandomAccessCollection & MutableCollection>: RandomAccessCollection where C.Element: Identifiable {
    public typealias Index = C.Index
    public struct Element: Identifiable { public let id: C.Element.ID; public let binding: Binding<C.Element> }
    let base: Binding<C>
    public var startIndex: C.Index { base.wrappedValue.startIndex }
    public var endIndex: C.Index { base.wrappedValue.endIndex }
    public func index(after i: C.Index) -> C.Index { base.wrappedValue.index(after: i) }
    public func index(before i: C.Index) -> C.Index { base.wrappedValue.index(before: i) }
    public subscript(i: C.Index) -> Element { Element(id: base.wrappedValue[i].id, binding: Binding(get: { base.wrappedValue[i] }, set: { var v = base.wrappedValue; v[i] = $0; base.wrappedValue = v })) }
}
extension ForEach where Content: View {
    public init<C>(_ data: Binding<C>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content) where Data == IdentifiedBindings<C>, ID == C.Element.ID, C: MutableCollection & RandomAccessCollection, C.Element: Identifiable { _items = IdentifiedBindings(base: data).map { ("\($0.id)", $0) }; _make = { content($0.binding) } }
}
@MainActor public protocol DynamicViewContent: View {}
extension ForEach: DynamicViewContent where Content: View {}
public struct _Dynamic<C: View>: _Primitive, DynamicViewContent { let c: C; public func _nodes(_ e: _Env) -> [_Node] { c._nodes(e) } }
extension DynamicViewContent {
    public func onDelete(perform action: ((IndexSet) -> Void)?) -> some DynamicViewContent { _Dynamic(c: self) }
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> some DynamicViewContent { _Dynamic(c: self) }
}
extension MutableCollection where Self: RangeReplaceableCollection, Index == Int {
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moved = source.map { self[$0] }, before = source.filter { $0 < destination }.count
        for i in source.sorted(by: >) { remove(at: i) }
        insert(contentsOf: moved, at: destination - before)
    }
}
extension RangeReplaceableCollection where Index == Int { public mutating func remove(atOffsets offsets: IndexSet) { for i in offsets.sorted(by: >) { remove(at: i) } } }

// MARK: Listen

@MainActor final class _SectionNode: _Node {
    let header: [_Node], rows: [_Node], footer: [_Node], env: _Env
    var rowColor: Color?
    init(_ h: [_Node], _ r: [_Node], _ f: [_Node], _ e: _Env) { header = h; rows = r; footer = f; env = e }
    private func text(_ n: [_Node]) -> _Node { _Stack(axis: 1, spacing: 0, alignment: .topLeading, n) }
    private func layout(_ w: CGFloat) -> (head: CGFloat, rows: [CGFloat], foot: CGFloat) {
        let head = header.isEmpty ? 0 : text(header).size(_Proposal(w: w - 72, h: nil)).height + 14
        let foot = footer.isEmpty ? 0 : text(footer).size(_Proposal(w: w - 72, h: nil)).height + 14
        return (head, rows.map { max(44, $0.size(_Proposal(w: w - 72, h: nil)).height + 22) }, foot)
    }
    override func size(_ p: _Proposal) -> CGSize { let w = p.w ?? 393, l = layout(w); return CGSize(width: w, height: l.head + l.rows.reduce(0, +) + l.foot + 22) }
    override func draw(_ r: CGRect, _ o: _SVG) {
        let l = layout(r.width)
        var y = r.minY + 8
        if !header.isEmpty { text(header).draw(CGRect(x: r.minX + 36, y: y, width: r.width - 72, height: l.head - 14), o); y += l.head }
        let box = CGRect(x: r.minX + 20, y: y, width: r.width - 40, height: l.rows.reduce(0, +))
        let color = rowColor ?? rows.lazy.compactMap { $0.traits.rowBackground }.first ?? Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1) : UIColor(red: 1, green: 1, blue: 1, alpha: 1) })
        if !rows.isEmpty { o.add("<path d=\"\(Path(roundedRect: box, cornerRadius: 12).svg)\" \(color._paint("fill", env))/>") }
        for (i, row) in rows.enumerated() {
            let h = l.rows[i], z = row.size(_Proposal(w: r.width - 72, h: nil))
            row.draw(CGRect(x: r.minX + 36, y: y + (h - z.height) / 2, width: r.width - 72, height: z.height), o)
            y += h
            if i < rows.count - 1 { o.add("<path d=\"M\(_f(r.minX + 36)) \(_f(y))H\(_f(box.maxX))\" stroke=\"#8888\" stroke-width=\"0.4\"/>") }
        }
        if !footer.isEmpty { text(footer).draw(CGRect(x: r.minX + 36, y: y + 8, width: r.width - 72, height: l.foot - 14), o) }
    }
}
@MainActor private func list(_ nodes: [_Node], _ e: _Env) -> [_Node] {
    var sections: [_Node] = [], loose: [_Node] = []
    func flush() { if !loose.isEmpty { sections.append(_SectionNode([], loose, [], e)); loose = [] } }
    for n in nodes { if n is _SectionNode { flush(); sections.append(n) } else { loose.append(n) } }
    flush()
    let kid = _Stack(axis: 1, spacing: 10, alignment: .topLeading, sections)
    return [_Wrap(kid, size: { _, p in CGSize(width: p.w ?? 393, height: p.h ?? 600) }, draw: { k, r, o in let s = k.size(_Proposal(w: r.width, h: nil)); k.draw(CGRect(x: r.minX, y: r.minY + 8, width: r.width, height: s.height), o) })]
}
public struct List<SelectionValue, Content: View>: _Primitive { let c: Content; public func _nodes(_ e: _Env) -> [_Node] { var i = e; i.isForm = true; i.axis = 1; return list(c._nodes(i), e) } }
extension List where SelectionValue == Never { public init(@ViewBuilder content: () -> Content) { c = content() } }
public struct Form<Content: View>: _Primitive { let c: Content; public init(@ViewBuilder content: () -> Content) { c = content() }; public func _nodes(_ e: _Env) -> [_Node] { var i = e; i.isForm = true; i.axis = 1; return list(c._nodes(i), e) } }
public struct Section<Parent, Content, Footer> { let h: Parent, c: Content, f: Footer }
extension Section: View where Parent: View, Content: View, Footer: View {
    public var body: Never { fatalError() }
    public func _nodes(_ e: _Env) -> [_Node] {
        var small = e; small.font = .footnote; small.color = Color.secondary; small.axis = 1
        return [_SectionNode(h._nodes(small.at("h")), c._nodes(e.at("c")), f._nodes(small.at("f")), e)]
    }
}
extension Section where Parent: View, Content: View, Footer: View { public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent, @ViewBuilder footer: () -> Footer) { h = header(); c = content(); f = footer() } }
extension Section where Parent == EmptyView, Content: View, Footer: View { public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) { h = EmptyView(); c = content(); f = footer() } }
extension Section where Parent: View, Content: View, Footer == EmptyView { public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) { h = header(); c = content(); f = EmptyView() } }
extension Section where Parent == EmptyView, Content: View, Footer == EmptyView { public init(@ViewBuilder content: () -> Content) { h = EmptyView(); c = content(); f = EmptyView() } }
extension Section where Parent == Text, Content: View, Footer == EmptyView {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) { h = Text(titleKey); c = content(); f = EmptyView() }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) { h = Text(title); c = content(); f = EmptyView() }
}
public struct DisclosureGroup<Label: View, Content: View>: _Primitive { let l: Label; public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) { l = label() }; public func _nodes(_ e: _Env) -> [_Node] { HStack { l; Spacer(); Image(systemName: "chevron.right") }._nodes(e) } }
extension DisclosureGroup where Label == Text { public init(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) { l = Text(titleKey) } }

// MARK: Navigation

@MainActor final class _NavNode: _Node {
    let kid: _Node, env: _Env
    init(_ k: _Node, _ e: _Env) { kid = k; env = e }
    override func size(_ p: _Proposal) -> CGSize { CGSize(width: p.w ?? 393, height: p.h ?? 852) }
    override func draw(_ r: CGRect, _ o: _SVG) {
        let t = kid.traits
        var y = r.minY + 54
        if !t.hidesBar {
            func bar(_ places: Set<Int>) -> _Node { _Stack(axis: 0, spacing: 14, alignment: .center, t.toolbar.filter { places.contains($0.place) }.flatMap(\.nodes)) }
            let left = bar([0]), right = bar([2]), mid = bar([1]), full = _Proposal(w: nil, h: 44)
            let ls = left.size(full), rs = right.size(full), ms = mid.size(full)
            left.draw(CGRect(x: r.minX + 20, y: y + (44 - ls.height) / 2, width: ls.width, height: ls.height), o)
            right.draw(CGRect(x: r.maxX - 20 - rs.width, y: y + (44 - rs.height) / 2, width: rs.width, height: rs.height), o)
            mid.draw(CGRect(x: r.midX - ms.width / 2, y: y + (44 - ms.height) / 2, width: ms.width, height: ms.height), o)
            func text(_ s: String, _ f: Font) -> _Node { var e = env; e.font = f; e.color = nil; e.lineLimit = 1; return _TextNode(s, e) }
            if t.inline, let title = t.title { let n = text(title, .system(.headline)), s = n.size(_Proposal(w: nil, h: nil)); n.draw(CGRect(x: r.midX - s.width / 2, y: y + (44 - s.height) / 2, width: s.width, height: s.height), o) }
            y += 44
            if !t.inline, let title = t.title { let n = text(title, .system(size: 34, weight: .heavy).width(.expanded)); n.draw(CGRect(x: r.minX + 16, y: y + 3, width: r.width - 32, height: 42), o); y += 52 }
        }
        if let search = t.search {
            o.add("<path d=\"\(Path(roundedRect: CGRect(x: r.minX + 16, y: y + 1, width: r.width - 32, height: 36), cornerRadius: 10).svg)\" fill=\"#767680\" fill-opacity=\"0.14\"/>")
            var e = env; e.color = Color.secondary; e.font = .body
            _TextNode(search, e).draw(CGRect(x: r.minX + 26, y: y + 8, width: r.width - 60, height: 22), o)
            y += 52
        }
        kid.draw(CGRect(x: r.minX, y: y, width: r.width, height: r.maxY - y), o)
    }
}
public struct NavigationPath: Equatable { public init() {}; public mutating func append<V: Hashable>(_ value: V) {}; public mutating func removeLast(_ k: Int = 1) {}; public var isEmpty: Bool { true }; public var count: Int { 0 } }
public struct NavigationStack<Data, Root: View>: _Primitive {
    let c: Root
    public func _nodes(_ e: _Env) -> [_Node] { var i = e; i.axis = 2; return [_NavNode(_Stack(axis: 2, spacing: 0, alignment: .center, c._nodes(i)), e)] }
}
extension NavigationStack where Data == NavigationPath {
    public init(@ViewBuilder root: () -> Root) { c = root() }
    public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) { c = root() }
}
public struct NavigationLink<Label: View, Destination: View>: _Primitive {
    let l: Label
    public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) { l = label() }
    public func _nodes(_ e: _Env) -> [_Node] { e.isForm && e.button == nil ? HStack { l; Spacer(); Image(systemName: "chevron.right").foregroundStyle(Color.secondary).font(.footnote) }._nodes(e) : Button(action: {}, label: { l })._nodes(e) }
}
extension NavigationLink where Destination == Never {
    public init<P: Hashable>(value: P?, @ViewBuilder label: () -> Label) { l = label() }
    public init<P: Hashable>(_ titleKey: LocalizedStringKey, value: P?) where Label == Text { l = Text(titleKey) }
    @_disfavoredOverload public init<S: StringProtocol, P: Hashable>(_ title: S, value: P?) where Label == Text { l = Text(title) }
}
public struct TabView<SelectionValue: Hashable, Content: View>: _Primitive {
    let sel: SelectionValue?, c: Content
    public init(selection: Binding<SelectionValue>?, @ViewBuilder content: () -> Content) { sel = selection?.wrappedValue; c = content() }
    public func _nodes(_ e: _Env) -> [_Node] {
        let pages = c._nodes(e)
        let shown = pages.first { $0.traits.tag == sel.map(AnyHashable.init) } ?? pages.first!
        return [_Wrap(shown, size: { _, p in CGSize(width: p.w ?? 393, height: p.h ?? 852) }, draw: { k, r, o in
            k.draw(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height - 83), o)
            o.add("<rect x=\"0\" y=\"\(_f(r.maxY - 83))\" width=\"\(_f(r.width))\" height=\"83\" \(Material()._paint("fill", e))/><path d=\"M0 \(_f(r.maxY - 83))h\(_f(r.width))\" stroke=\"#8886\" stroke-width=\"0.5\"/>")
            let w = r.width / CGFloat(pages.count)
            for (i, page) in pages.enumerated() {
                let item = _Stack(axis: 1, spacing: 3, alignment: .center, page.traits.tab ?? [])
                let s = item.size(_Proposal(w: w, h: 50))
                o.add("<g opacity=\"\(page === shown ? 1 : 0.45)\">"); item.draw(CGRect(x: r.minX + w * (CGFloat(i) + 0.5) - s.width / 2, y: r.maxY - 76, width: s.width, height: s.height), o); o.add("</g>")
            }
        })]
    }
}

@MainActor public protocol ToolbarContent { associatedtype Body: ToolbarContent; @ToolbarContentBuilder @MainActor var body: Body { get }; func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] }
extension ToolbarContent { public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { body._items(e) } }
extension Never: ToolbarContent { public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { [] } }
public protocol _ToolbarPrimitive: ToolbarContent where Body == Never {}
extension _ToolbarPrimitive { @MainActor public var body: Never { fatalError() } }
public struct ToolbarItemPlacement: Sendable { let p: Int; public static let automatic = ToolbarItemPlacement(p: 2), principal = ToolbarItemPlacement(p: 1), confirmationAction = ToolbarItemPlacement(p: 2), cancellationAction = ToolbarItemPlacement(p: 0), topBarLeading = ToolbarItemPlacement(p: 0), topBarTrailing = ToolbarItemPlacement(p: 2), bottomBar = ToolbarItemPlacement(p: 3), keyboard = ToolbarItemPlacement(p: 4), primaryAction = ToolbarItemPlacement(p: 2) }
public struct ToolbarItem<ID, Content: View>: _ToolbarPrimitive { let p: ToolbarItemPlacement, c: Content; public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { [(p.p, c._nodes(e.at("tb")))] } }
extension ToolbarItem where ID == () { public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) { p = placement; c = content() } }
public struct ToolbarItemGroup<Content: View>: _ToolbarPrimitive { let p: ToolbarItemPlacement, c: Content; public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) { p = placement; c = content() }; public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { [(p.p, c._nodes(e.at("tb")))] } }
public struct _ToolbarTuple<T>: _ToolbarPrimitive { let list: [@MainActor (_Env) -> [(place: Int, nodes: [_Node])]]; public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { list.flatMap { $0(e) } } }
extension Optional: ToolbarContent where Wrapped: ToolbarContent { public var body: Never { fatalError() }; public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { map { $0._items(e) } ?? [] } }
extension _ConditionalContent: ToolbarContent where A: ToolbarContent, B: ToolbarContent { public var body: Never { fatalError() }; public func _items(_ e: _Env) -> [(place: Int, nodes: [_Node])] { switch self { case let .a(v): v._items(e); case let .b(v): v._items(e) } } }
@MainActor @resultBuilder public enum ToolbarContentBuilder {
    public static func buildExpression<C: ToolbarContent>(_ content: C) -> C { content }
    public static func buildBlock<C: ToolbarContent>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: ToolbarContent>(_ content: repeat each C) -> _ToolbarTuple<(repeat each C)> {
        var list: [@MainActor (_Env) -> [(place: Int, nodes: [_Node])]] = []
        func add<V: ToolbarContent>(_ v: V) { list.append { v._items($0) } }
        repeat add(each content)
        return _ToolbarTuple(list: list)
    }
    public static func buildIf<C: ToolbarContent>(_ content: C?) -> C? { content }
    public static func buildEither<A: ToolbarContent, B: ToolbarContent>(first: A) -> _ConditionalContent<A, B> { .a(first) }
    public static func buildEither<A: ToolbarContent, B: ToolbarContent>(second: B) -> _ConditionalContent<A, B> { .b(second) }
}
public struct ToolbarPlacement: Sendable { public static let navigationBar = ToolbarPlacement(), tabBar = ToolbarPlacement(), automatic = ToolbarPlacement() }
public enum Visibility: Hashable, Sendable { case automatic, visible, hidden }

// MARK: Bedienelemente

public struct ButtonRole: Equatable, Sendable { let id: Int; public static let destructive = ButtonRole(id: 1), cancel = ButtonRole(id: 2) }
public struct Button<Label: View>: _Primitive {
    let l: Label, role: ButtonRole?
    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) { l = label(); role = nil }
    public init(role: ButtonRole?, action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) { l = label(); self.role = role }
    init(l: Label, role: ButtonRole?) { self.l = l; self.role = role }
    public func _nodes(_ e: _Env) -> [_Node] {
        var inner = e; inner.button = nil
        if let style = e.button { return style(ButtonStyleConfiguration(role: role, label: .init(make: { l._nodes($0) }), isPressed: false), inner) }
        if inner.color == nil { inner.color = role == .destructive ? Color.red : (e.tint ?? Color.blue) }
        if e.isForm { return HStack { l; Spacer(minLength: 0) }._nodes(inner) }
        return l._nodes(inner)
    }
}
extension Button where Label == Text {
    public init(_ titleKey: LocalizedStringKey, action: @escaping @MainActor () -> Void) { self.init(l: Text(titleKey), role: nil) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, action: @escaping @MainActor () -> Void) { self.init(l: Text(title), role: nil) }
    public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping @MainActor () -> Void) { self.init(l: Text(titleKey), role: role) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) { self.init(l: Text(title), role: role) }
}
extension Button where Label == SwiftUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, action: @escaping @MainActor () -> Void) { self.init(l: SwiftUI.Label(titleKey, systemImage: systemImage), role: nil) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage: String, action: @escaping @MainActor () -> Void) { self.init(l: SwiftUI.Label(title, systemImage: systemImage), role: nil) }
    public init(_ titleKey: LocalizedStringKey, systemImage: String, role: ButtonRole?, action: @escaping @MainActor () -> Void) { self.init(l: SwiftUI.Label(titleKey, systemImage: systemImage), role: role) }
}
public struct EditButton: _Primitive { public init() {}; public func _nodes(_ e: _Env) -> [_Node] { Button("Bearbeiten") {}._nodes(e) } }
public struct Label<Title: View, Icon: View>: _Primitive {
    let t: Title, i: Icon
    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) { t = title(); i = icon() }
    init(t: Title, i: Icon) { self.t = t; self.i = i }
    public func _nodes(_ e: _Env) -> [_Node] {
        if let style = e.label { return style(LabelStyleConfiguration(title: .init(make: { t._nodes($0) }), icon: .init(make: { i._nodes($0) })), e) }
        if e.hidesLabel { return i._nodes(e) }
        if e.axis == 9 { return i._nodes(e) + t._nodes(e) }
        return HStack(spacing: 7) { i; t }._nodes(e)
    }
}
extension Label where Title == Text, Icon == Image {
    public init(_ titleKey: LocalizedStringKey, systemImage name: String) { self.init(t: Text(titleKey), i: Image(systemName: name)) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage name: String) { self.init(t: Text(title), i: Image(systemName: name)) }
}
public struct _Hole: _Primitive { let make: @MainActor (_Env) -> [_Node]; public func _nodes(_ e: _Env) -> [_Node] { make(e) } }
@MainActor @preconcurrency public protocol LabelStyle { associatedtype Body: View; @ViewBuilder func makeBody(configuration: Configuration) -> Body; typealias Configuration = LabelStyleConfiguration }
public struct LabelStyleConfiguration { public typealias Title = _Hole; public typealias Icon = _Hole; public let title: Title, icon: Icon }
@MainActor @preconcurrency public protocol ButtonStyle { associatedtype Body: View; @ViewBuilder func makeBody(configuration: Configuration) -> Body; typealias Configuration = ButtonStyleConfiguration }
public struct ButtonStyleConfiguration { public typealias Label = _Hole; public let role: ButtonRole?; public let label: Label; public let isPressed: Bool }
@MainActor @preconcurrency public protocol PrimitiveButtonStyle {}
public struct PlainButtonStyle: PrimitiveButtonStyle { public nonisolated init() {} }
extension PrimitiveButtonStyle where Self == PlainButtonStyle { public static var plain: PlainButtonStyle { PlainButtonStyle() } }
public struct Menu<Label: View, Content: View>: _Primitive { let l: Label; public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) { l = label() }; public func _nodes(_ e: _Env) -> [_Node] { Button(action: {}, label: { l })._nodes(e) } }
public struct Link<Label: View>: _Primitive { let l: Label; public func _nodes(_ e: _Env) -> [_Node] { Button(action: {}, label: { l })._nodes(e) } }
extension Link where Label == Text { public init(_ titleKey: LocalizedStringKey, destination: URL) { l = Text(titleKey) }; @_disfavoredOverload public init<S: StringProtocol>(_ title: S, destination: URL) { l = Text(title) } }
public struct ShareLink<Label: View>: _Primitive { let l: Label; public func _nodes(_ e: _Env) -> [_Node] { Button(action: {}, label: { l })._nodes(e) } }
extension ShareLink where Label == SwiftUI.Label<Text, Image> { public init(_ titleKey: LocalizedStringKey, item: URL) { l = SwiftUI.Label(titleKey, systemImage: "square.and.arrow.up") } }
@MainActor public protocol ToggleStyle {}
public struct ButtonToggleStyle: ToggleStyle {}
public struct SwitchToggleStyle: ToggleStyle {}
extension ToggleStyle where Self == ButtonToggleStyle { public static var button: ButtonToggleStyle { ButtonToggleStyle() } }
extension ToggleStyle where Self == SwitchToggleStyle { public static var `switch`: SwitchToggleStyle { SwitchToggleStyle() } }
extension View { public func toggleStyle<S: ToggleStyle>(_ s: S) -> some View { self } }
public struct Toggle<Label: View>: _Primitive {
    let l: Label, on: Bool
    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) { l = label(); on = isOn.wrappedValue }
    init(l: Label, on: Bool) { self.l = l; self.on = on }
    public func _nodes(_ e: _Env) -> [_Node] {
        let knob = ZStack(alignment: on ? .trailing : .leading) { Capsule().fill(on ? (e.tint ?? Color.green) : Color.secondary.opacity(0.3)); Circle().fill(Color.white).frame(width: 27, height: 27).padding(2) }.frame(width: 51, height: 31)
        return e.hidesLabel ? knob._nodes(e) : HStack { l; Spacer(); knob }._nodes(e)
    }
}
extension Toggle where Label == Text { public init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) { self.init(l: Text(titleKey), on: isOn.wrappedValue) }; @_disfavoredOverload public init<S: StringProtocol>(_ title: S, isOn: Binding<Bool>) { self.init(l: Text(title), on: isOn.wrappedValue) } }
extension Toggle where Label == SwiftUI.Label<Text, Image> { public init(_ titleKey: LocalizedStringKey, systemImage: String, isOn: Binding<Bool>) { self.init(l: SwiftUI.Label(titleKey, systemImage: systemImage), on: isOn.wrappedValue) } }
public struct Slider<Label: View, ValueLabel: View>: _Primitive {
    let share: Double
    public func _nodes(_ e: _Env) -> [_Node] { GeometryReader { p in ZStack(alignment: .leading) { Capsule().fill(Color.secondary.opacity(0.25)).frame(height: 4); Capsule().fill(e.tint ?? Color.blue).frame(width: p.size.width * share, height: 4); Circle().fill(Color.white).overlay(Circle().strokeBorder(Color.secondary.opacity(0.4), lineWidth: 0.5)).frame(width: 27, height: 27).offset(x: (p.size.width - 27) * share) }.frame(width: p.size.width, height: 34) }.frame(height: 34)._nodes(e) }
}
extension Slider where Label == EmptyView, ValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(value: Binding<V>, in bounds: ClosedRange<V> = 0 ... 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) where V.Stride: BinaryFloatingPoint { share = Double((value.wrappedValue - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound)) }
    public init<V: BinaryFloatingPoint>(value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) where V.Stride: BinaryFloatingPoint { share = Double((value.wrappedValue - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound)) }
}
public struct Stepper<Label: View>: _Primitive { let l: Label; public func _nodes(_ e: _Env) -> [_Node] { HStack { l; Spacer(); HStack(spacing: 22) { Image(systemName: "minus"); Image(systemName: "plus") }.padding(.horizontal, 14).frame(height: 32).background(Color.secondary.opacity(0.16), in: .rect(cornerRadius: 8)) }._nodes(e) } }
extension Stepper where Label == Text {
    public init<V: Strideable>(_ titleKey: LocalizedStringKey, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) { l = Text(titleKey) }
    @_disfavoredOverload public init<S: StringProtocol, V: Strideable>(_ title: S, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) { l = Text(title) }
}
@MainActor private func input(_ text: String, _ placeholder: String, _ e: _Env, secure: Bool = false) -> [_Node] {
    var inner = e; if text.isEmpty { inner.color = Color.secondary.opacity(0.7) }
    let t = _TextNode(text.isEmpty ? placeholder : (secure ? String(repeating: "•", count: text.count) : text), inner)
    return [_Wrap(t, size: { k, p in let s = k.size(p); return CGSize(width: p.w ?? s.width, height: s.height) }, draw: { k, r, o in k.draw(r, o) })]
}
public struct TextField<Label: View>: _Primitive { let ph: String, tx: String; public func _nodes(_ e: _Env) -> [_Node] { input(tx, ph, e) } }
extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>) { ph = titleKey.text; tx = text.wrappedValue }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>) { ph = String(title); tx = text.wrappedValue }
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, axis: Axis) { ph = titleKey.text; tx = text.wrappedValue }
}
public struct SecureField<Label: View>: _Primitive { let ph: String, tx: String; public func _nodes(_ e: _Env) -> [_Node] { input(tx, ph, e, secure: true) } }
extension SecureField where Label == Text { public init(_ titleKey: LocalizedStringKey, text: Binding<String>) { ph = titleKey.text; tx = text.wrappedValue } }
public struct TextEditor: _Primitive { let tx: String; public init(text: Binding<String>) { tx = text.wrappedValue }; public func _nodes(_ e: _Env) -> [_Node] { [_Wrap(_TextNode(tx, e), size: { _, p in CGSize(width: p.w ?? 300, height: p.h ?? 200) })] } }
public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: _Primitive {
    let sel: SelectionValue, c: Content, l: Label
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) { sel = selection.wrappedValue; c = content(); l = label() }
    public func _nodes(_ e: _Env) -> [_Node] {
        var inner = e; inner.axis = 1
        let options = c._nodes(inner), current = AnyHashable(sel)
        if e.segmented {
            return [_Wrap(_Space(0), size: { _, p in CGSize(width: p.w ?? 300, height: 32) }, draw: { _, r, o in
                o.add("<path d=\"\(Path(roundedRect: r, cornerRadius: 9).svg)\" fill=\"#767680\" fill-opacity=\"0.14\"/>")
                let w = r.width / CGFloat(max(1, options.count))
                for (i, n) in options.enumerated() {
                    let cell = CGRect(x: r.minX + w * CGFloat(i), y: r.minY, width: w, height: r.height)
                    if n.traits.tag == current { o.add("<path d=\"\(Path(roundedRect: cell.insetBy(dx: 2, dy: 2), cornerRadius: 7).svg)\" fill=\"\(e.values.colorScheme == .dark ? "#636366" : "#FFFFFF")\"/>") }
                    var small = e; small.font = .system(.footnote, weight: .medium)
                    let t = (n as? _Wrap)?.kid as? _TextNode
                    let label = _TextNode(t?.text ?? "", small), s = label.size(_Proposal(w: nil, h: nil))
                    label.draw(CGRect(x: cell.midX - s.width / 2, y: cell.midY - s.height / 2, width: s.width, height: s.height), o)
                }
            })]
        }
        let shown = options.first { $0.traits.tag == current }
        let value = AnyView { _ in shown.map { [$0] } ?? [] }
        let menu = HStack(spacing: 4) { value; Image(systemName: "chevron.down").font(.footnote) }
        return e.isForm ? HStack { l; Spacer(); menu.foregroundStyle(Color.secondary) }._nodes(e) : menu._nodes(e)
    }
}
extension Picker where Label == Text { public init(_ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) { sel = selection.wrappedValue; c = content(); l = Text(titleKey) }; @_disfavoredOverload public init<S: StringProtocol>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) { sel = selection.wrappedValue; c = content(); l = Text(title) } }
public struct DatePickerComponents: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let hourAndMinute = DatePickerComponents(rawValue: 1), date = DatePickerComponents(rawValue: 2) }
public struct DatePicker<Label: View>: _Primitive { let l: Label; public func _nodes(_ e: _Env) -> [_Node] { HStack { l; Spacer(); Text("17:00").padding(6).background(Color.secondary.opacity(0.16), in: .rect(cornerRadius: 8)) }._nodes(e) } }
extension DatePicker where Label == Text {
    public init(_ titleKey: LocalizedStringKey, selection: Binding<Date>, displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) { l = Text(titleKey) }
    public init(_ titleKey: LocalizedStringKey, selection: Binding<Date>, in range: PartialRangeThrough<Date>, displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) { l = Text(titleKey) }
}
public struct LabeledContent<Label, Content> { let l: Label, c: Content }
extension LabeledContent: View where Label: View, Content: View { public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { HStack { l; Spacer(); c.foregroundStyle(Color.secondary) }._nodes(e) } }
extension LabeledContent where Label == Text, Content == Text { public init<S: StringProtocol>(_ titleKey: LocalizedStringKey, value: S) { l = Text(titleKey); c = Text(value) }; @_disfavoredOverload public init<S1: StringProtocol, S2: StringProtocol>(_ title: S1, value: S2) { l = Text(title); c = Text(value) } }
public struct ProgressView<Label: View, CurrentValueLabel: View>: _Primitive { let share: Double?; public func _nodes(_ e: _Env) -> [_Node] { if let share { GeometryReader { p in ZStack(alignment: .leading) { Capsule().fill(Color.secondary.opacity(0.25)); Capsule().fill(e.tint ?? Color.blue).frame(width: p.size.width * share) } }.frame(height: 4)._nodes(e) } else { Circle().strokeBorder(Color.secondary, lineWidth: 2).frame(width: 20, height: 20)._nodes(e) } } }
extension ProgressView where CurrentValueLabel == EmptyView { public init() where Label == EmptyView { share = nil }; public init<V: BinaryFloatingPoint>(value: V?, total: V = 1) where Label == EmptyView { share = value.map { Double($0 / total) } } }
extension ProgressView { public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label, @ViewBuilder currentValueLabel: () -> CurrentValueLabel) { share = 0.6 } }

public protocol TimelineSchedule { associatedtype Entries }
public struct PeriodicTimelineSchedule: TimelineSchedule { public typealias Entries = [Date] }
public struct AnimationTimelineSchedule: TimelineSchedule { public typealias Entries = [Date] }
extension TimelineSchedule where Self == PeriodicTimelineSchedule { public static func periodic(from startDate: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule { PeriodicTimelineSchedule() } }
extension TimelineSchedule where Self == AnimationTimelineSchedule { public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule { AnimationTimelineSchedule() } }
public struct TimelineView<Schedule: TimelineSchedule, Content> { public struct Context { public let date: Date }; let c: (TimelineViewDefaultContext) -> Content }
public typealias TimelineViewDefaultContext = TimelineView<PeriodicTimelineSchedule, Never>.Context
extension TimelineView: View where Content: View { public init(_ schedule: Schedule, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) { c = content }; public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { c(.init(date: Date()))._nodes(e) } }

public struct Alert {
    public struct Button { public static func `default`(_ label: Text, action: (() -> Void)? = {}) -> Button { Button() }; public static func cancel(_ label: Text, action: (() -> Void)? = {}) -> Button { Button() } }
    public init(title: Text, message: Text? = nil, dismissButton: Button? = nil) {}
}

// MARK: Gesten

public protocol Gesture<Value> { associatedtype Value; associatedtype Body: Gesture; var body: Body { get } }
extension Never: Gesture { public typealias Value = Never }
public struct _G<Value>: Gesture { public var body: Never { fatalError() } }
public struct DragGesture: Gesture { public struct Value: Equatable, Sendable { public var translation: CGSize { .zero }; public var location: CGPoint { .zero }; public var startLocation: CGPoint { .zero } }; public init(minimumDistance: CGFloat = 10, coordinateSpace: LocalCoordinateSpace = .local) {}; public var body: Never { fatalError() } }
extension Gesture { public func onChanged(_ action: @escaping (Value) -> Void) -> some Gesture<Value> { _G<Value>() }; public func onEnded(_ action: @escaping (Value) -> Void) -> some Gesture<Value> { _G<Value>() } }
public struct GestureMask: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let none = GestureMask([]), gesture = GestureMask(rawValue: 1), subviews = GestureMask(rawValue: 2), all = GestureMask(rawValue: 3) }
public protocol CoordinateSpaceProtocol {}
public struct LocalCoordinateSpace: CoordinateSpaceProtocol {}
extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace { public static var local: LocalCoordinateSpace { LocalCoordinateSpace() } }

// MARK: Bedienungshilfen

public struct AccessibilityTraits: OptionSet, Sendable { public let rawValue: UInt64; public init(rawValue: UInt64) { self.rawValue = rawValue }; public static let isButton = AccessibilityTraits(rawValue: 1), isHeader = AccessibilityTraits(rawValue: 2), isSelected = AccessibilityTraits(rawValue: 4), isImage = AccessibilityTraits(rawValue: 8), updatesFrequently = AccessibilityTraits(rawValue: 16) }
public struct AccessibilityChildBehavior: Hashable { public static let ignore = AccessibilityChildBehavior(), contain = AccessibilityChildBehavior(), combine = AccessibilityChildBehavior() }
public enum AccessibilityAdjustmentDirection: Sendable { case increment, decrement }

// MARK: Dateien

public protocol FileDocument {
    static var readableContentTypes: [UTType] { get }
    init(configuration: Self.ReadConfiguration) throws
    typealias ReadConfiguration = FileDocumentReadConfiguration
    func fileWrapper(configuration: Self.WriteConfiguration) throws -> FileWrapper
    typealias WriteConfiguration = FileDocumentWriteConfiguration
}
public struct FileDocumentReadConfiguration { public let contentType: UTType; public let file: FileWrapper }
public struct FileDocumentWriteConfiguration { public let contentType: UTType; public let existingFile: FileWrapper? }
public class FileWrapper { public init(regularFileWithContents contents: Data) {}; public var regularFileContents: Data? { nil } }

// MARK: UIKit

@MainActor public class UIHostingController<Content: View>: UIViewController { public let rootView: Content; public init(rootView: Content) { self.rootView = rootView; super.init() } }
@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never {
    associatedtype UIViewType: UIView
    associatedtype Coordinator = Void
    func makeUIView(context: Context) -> UIViewType
    func updateUIView(_ uiView: UIViewType, context: Context)
    static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
    typealias Context = UIViewRepresentableContext<Self>
}
extension UIViewRepresentable { public static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator) {}; public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { Color(red: 0.25, green: 0.27, blue: 0.27)._nodes(e) } }
extension UIViewRepresentable where Coordinator == Void { public func makeCoordinator() {} }
@MainActor public struct UIViewRepresentableContext<R: UIViewRepresentable> { public let coordinator: R.Coordinator }
@MainActor @preconcurrency public protocol UIViewControllerRepresentable: View where Body == Never {
    associatedtype UIViewControllerType: UIViewController
    associatedtype Coordinator = Void
    func makeUIViewController(context: Context) -> UIViewControllerType
    func updateUIViewController(_ uiViewController: UIViewControllerType, context: Context)
    func makeCoordinator() -> Coordinator
    typealias Context = UIViewControllerRepresentableContext<Self>
}
extension UIViewControllerRepresentable { public var body: Never { fatalError() }; public func _nodes(_ e: _Env) -> [_Node] { [] } }
@MainActor public struct UIViewControllerRepresentableContext<R: UIViewControllerRepresentable> { public let coordinator: R.Coordinator }

// MARK: App

@MainActor @preconcurrency public protocol Scene { associatedtype Body: Scene; @SceneBuilder var body: Body { get } }
extension Never: Scene {}
@resultBuilder public enum SceneBuilder { public static func buildBlock<C: Scene>(_ content: C) -> C { content } }
public struct WindowGroup<Content: View>: Scene { public init(@ViewBuilder content: () -> Content) {}; public var body: Never { fatalError() } }
@MainActor @preconcurrency public protocol App { associatedtype Body: Scene; @SceneBuilder var body: Body { get }; init() }
extension App { public static func main() {} }
