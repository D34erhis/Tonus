public protocol ViewModifier { associatedtype Body: View; @ViewBuilder @MainActor func body(content: Content) -> Body; typealias Content = _ViewModifier_Content<Self> }
public struct _ViewModifier_Content<M: ViewModifier>: _Primitive { let make: @MainActor (_Env) -> [_Node]; public func _nodes(_ e: _Env) -> [_Node] { make(e) } }
public protocol ListStyle {}
public struct InsetGroupedListStyle: ListStyle {}
extension ListStyle where Self == InsetGroupedListStyle { public static var insetGrouped: InsetGroupedListStyle { InsetGroupedListStyle() } }
public protocol PickerStyle {}
public struct SegmentedPickerStyle: PickerStyle {}
extension PickerStyle where Self == SegmentedPickerStyle { public static var segmented: SegmentedPickerStyle { SegmentedPickerStyle() } }
public protocol DatePickerStyle {}
public struct GraphicalDatePickerStyle: DatePickerStyle {}
extension DatePickerStyle where Self == GraphicalDatePickerStyle { public static var graphical: GraphicalDatePickerStyle { GraphicalDatePickerStyle() } }
public struct ScrollDismissesKeyboardMode: Sendable { public static let interactively = ScrollDismissesKeyboardMode(), immediately = ScrollDismissesKeyboardMode() }
public struct PresentationDetent: Hashable, Sendable { public static let medium = PresentationDetent(), large = PresentationDetent(); public static func height(_ h: CGFloat) -> PresentationDetent { PresentationDetent() }; public static func fraction(_ f: CGFloat) -> PresentationDetent { PresentationDetent() } }
public struct SearchFieldPlacement: Sendable { public enum NavigationBarDrawerDisplayMode: Sendable { case automatic, always }; public static func navigationBarDrawer(displayMode: NavigationBarDrawerDisplayMode) -> SearchFieldPlacement { SearchFieldPlacement() }; public static let automatic = SearchFieldPlacement() }
public struct ButtonRepeatBehavior: Hashable, Sendable { public static let enabled = ButtonRepeatBehavior(), disabled = ButtonRepeatBehavior() }
public struct SafeAreaRegions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let all = SafeAreaRegions(rawValue: 1), keyboard = SafeAreaRegions(rawValue: 2) }
public enum NavigationBarItem { public enum TitleDisplayMode: Sendable { case automatic, inline, large } }
public struct SubmitTriggers: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let text = SubmitTriggers(rawValue: 1) }

@MainActor private func clamp(_ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { max(a, min(b, v)) }

extension View {
    // Hilfen
    func _env(_ change: @escaping (inout _Env) -> Void) -> AnyView { AnyView { e in var e = e; change(&e); return self._nodes(e) } }
    func _wrap(_ make: @escaping @MainActor (_Node, _Env) -> _Node) -> AnyView { AnyView { e in self._nodes(e).map { make($0, e) } } }
    func _trait(_ make: @escaping @MainActor (_Env) -> _Traits) -> AnyView { AnyView { e in
        let nodes = self._nodes(e), t = make(e)
        guard let first = nodes.first else { return nodes }
        let w = _Wrap(first); w.extra = t
        return [w] + nodes.dropFirst()
    } }
    func _run(_ name: String, _ work: @escaping @MainActor () async -> Void) -> AnyView { AnyView { e in _Runtime.actions[e.path + "#" + name] = work; return self._nodes(e) } }
    var _same: AnyView { AnyView { self._nodes($0) } }

    public func modifier<T: ViewModifier>(_ modifier: T) -> some View { AnyView { e in let own = e.at(String(describing: T.self)); _Runtime.bind(modifier, own); return _Runtime.scoped(own) { modifier.body(content: .init(make: { self._nodes($0) }))._nodes(own) } } }
    // Aussehen
    public func font(_ font: Font?) -> some View { _env { if let font { $0.font = font } } }
    public func fontWeight(_ weight: Font.Weight?) -> some View { _env { $0.weight = weight } }
    public func monospacedDigit() -> some View { _env { $0.mono = true } }
    public func imageScale(_ scale: Image.Scale) -> some View { _env { $0.imageScale = scale == .small ? 0.8 : (scale == .large ? 1.25 : 1) } }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View { _env { $0.color = style } }
    public func tint(_ tint: Color?) -> some View { _env { $0.tint = tint } }
    public func opacity(_ opacity: Double) -> some View { _wrap { n, _ in _Wrap(n, draw: { k, r, o in guard opacity > 0 else { return }; if opacity >= 1 { k.draw(r, o) } else { o.add("<g opacity=\"\(_f(opacity))\">"); k.draw(r, o); o.add("</g>") } }) } }
    private func layer<V: View>(_ v: V, _ a: Alignment, over: Bool) -> AnyView {
        _wrap { n, e in
            var inner = e; inner.axis = 2; inner.button = nil
            let l = _Stack(axis: 2, spacing: 0, alignment: a, v._nodes(inner.at("layer")))
            @MainActor func place(_ r: CGRect, _ o: _SVG) { let s = l.size(_Proposal(w: r.width, h: r.height)); l.draw(CGRect(x: r.minX + (r.width - s.width) * a.fx, y: r.minY + (r.height - s.height) * a.fy, width: s.width, height: s.height), o) }
            return _Wrap(n, draw: { k, r, o in if !over { place(r, o) }; k.draw(r, o); if over { place(r, o) } })
        }
    }
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { layer(content(), alignment, over: false) }
    @_disfavoredOverload public func background<V: View>(_ background: V, alignment: Alignment = .center) -> some View { layer(background, alignment, over: false) }
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { layer(_ShapeView(shape: Rectangle(), style: style), .center, over: false) }
    public func background<S: ShapeStyle, T: InsettableShape>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { layer(_ShapeView(shape: shape, style: style), .center, over: false) }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { layer(content(), alignment, over: true) }
    @_disfavoredOverload public func overlay<O: View>(_ overlay: O, alignment: Alignment = .center) -> some View { layer(overlay, alignment, over: true) }
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View { _wrap { n, _ in _Wrap(n, draw: { k, r, o in let id = o.clip(shape.path(in: r).svg); o.add("<g clip-path=\"url(#\(id))\">"); k.draw(r, o); o.add("</g>") }) } }
    public func clipped(antialiased: Bool = false) -> some View { clipShape(Rectangle()) }
    public func preferredColorScheme(_ colorScheme: ColorScheme?) -> some View { _same }
    public func contentTransition(_ transition: ContentTransition) -> some View { _same }
    public func labelsHidden() -> some View { _env { $0.hidesLabel = true } }
    // Text
    public func lineLimit(_ number: Int?) -> some View { _env { $0.lineLimit = number } }
    public func lineLimit(_ limit: ClosedRange<Int>) -> some View { _env { $0.lineLimit = limit.upperBound } }
    public func minimumScaleFactor(_ factor: CGFloat) -> some View { _env { $0.minScale = factor } }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View { _env { $0.align = alignment } }
    public func keyboardType(_ type: UIKeyboardType) -> some View { _same }
    public func textContentType(_ type: UITextContentType?) -> some View { _same }
    public func onSubmit(of triggers: SubmitTriggers = .text, _ action: @escaping () -> Void) -> some View { _same }
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View { _same }
    public func focused<Value: Hashable>(_ binding: FocusState<Value>.Binding, equals value: Value) -> some View { _same }
    public func submitLabel(_ submitLabel: SubmitLabel) -> some View { _same }
    // Maße
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        _wrap { n, _ in _Wrap(n, size: { k, p in let s = k.size(_Proposal(w: width ?? p.w, h: height ?? p.h)); return CGSize(width: width ?? s.width, height: height ?? s.height) }, draw: { k, r, o in
            let s = k.size(_Proposal(w: r.width, h: r.height)); k.draw(CGRect(x: r.minX + (r.width - s.width) * alignment.fx, y: r.minY + (r.height - s.height) * alignment.fy, width: s.width, height: s.height), o) }) }
    }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        func ask(_ p: CGFloat?, _ lo: CGFloat?, _ hi: CGFloat?) -> CGFloat? { p.map { max(lo ?? 0, min(hi ?? .infinity, $0)) } }
        func answer(_ p: CGFloat?, _ s: CGFloat, _ lo: CGFloat?, _ hi: CGFloat?) -> CGFloat {
            let want = p ?? s
            if let lo, let hi { return min(max(lo, want), hi).isFinite ? min(max(lo, want), hi) : max(lo, s) }
            if let lo { return max(lo, s) }
            if let hi { let v = min(max(want, s), hi); return v.isFinite ? v : s }
            return s
        }
        return _wrap { n, _ in _Wrap(n, size: { k, p in let s = k.size(_Proposal(w: ask(p.w, minWidth, maxWidth), h: ask(p.h, minHeight, maxHeight))); return CGSize(width: answer(p.w, s.width, minWidth, maxWidth), height: answer(p.h, s.height, minHeight, maxHeight)) }, draw: { k, r, o in
            let s = k.size(_Proposal(w: r.width, h: r.height)); k.draw(CGRect(x: r.minX + (r.width - s.width) * alignment.fx, y: r.minY + (r.height - s.height) * alignment.fy, width: s.width, height: s.height), o) }) }
    }
    public func padding(_ i: EdgeInsets) -> some View {
        _wrap { n, _ in _Wrap(n, size: { k, p in let s = k.size(_Proposal(w: p.w.map { max(0, $0 - i.leading - i.trailing) }, h: p.h.map { max(0, $0 - i.top - i.bottom) })); return CGSize(width: s.width + i.leading + i.trailing, height: s.height + i.top + i.bottom) }, draw: { k, r, o in k.draw(CGRect(x: r.minX + i.leading, y: r.minY + i.top, width: r.width - i.leading - i.trailing, height: r.height - i.top - i.bottom), o) }) }
    }
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { let l = length ?? 16; return padding(EdgeInsets(top: edges.contains(.top) ? l : 0, leading: edges.contains(.leading) ? l : 0, bottom: edges.contains(.bottom) ? l : 0, trailing: edges.contains(.trailing) ? l : 0)) }
    public func padding(_ length: CGFloat) -> some View { padding(EdgeInsets(top: length, leading: length, bottom: length, trailing: length)) }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { _wrap { n, _ in _Wrap(n, draw: { k, r, o in k.draw(r.offsetBy(dx: x, dy: y), o) }) } }
    public func fixedSize() -> some View { fixedSize(horizontal: true, vertical: true) }
    public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { _wrap { n, _ in _Wrap(n, size: { k, p in k.size(_Proposal(w: horizontal ? nil : p.w, h: vertical ? nil : p.h)) }) } }
    public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> some View {
        _wrap { n, _ in
            @MainActor func fit(_ k: _Node, _ p: _Proposal) -> _Proposal {
                let ideal = k.size(_Proposal(w: nil, h: nil)), ratio = aspectRatio ?? (ideal.width / max(1, ideal.height))
                switch (p.w, p.h) {
                case let (w?, h?): let byWidth = contentMode == .fit ? w / ratio <= h : w / ratio >= h; return byWidth ? _Proposal(w: w, h: w / ratio) : _Proposal(w: h * ratio, h: h)
                case let (w?, nil): return _Proposal(w: w, h: w / ratio)
                case let (nil, h?): return _Proposal(w: h * ratio, h: h)
                default: return p
                }
            }
            return _Wrap(n, size: { k, p in k.size(fit(k, p)) }, draw: { k, r, o in k.draw(r, o) })
        }
    }
    public func scaledToFill() -> some View { _same }
    public func scaledToFit() -> some View { _same }
    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View { _wrap { n, _ in _Wrap(n, draw: { k, r, o in o.add("<g transform=\"rotate(\(_f(angle.deg)) \(_f(r.midX)) \(_f(r.midY)))\">"); k.draw(r, o); o.add("</g>") }) } }
    public func rotation3DEffect(_ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, anchorZ: CGFloat = 0, perspective: CGFloat = 1) -> some View { _same }
    public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { _same }
    public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { _same }
    public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View {
        let v = content()
        return AnyView { e in
            var inner = e; inner.axis = 1
            let main = _Stack(axis: 2, spacing: 0, alignment: .center, self._nodes(e)), bar = _Stack(axis: 1, spacing: 0, alignment: .center, v._nodes(inner.at("inset")))
            return [_Wrap(main, draw: { k, r, o in
                let s = bar.size(_Proposal(w: r.width, h: nil))
                let h = s.height, isBottom = edge == .bottom, home: CGFloat = isBottom && r.maxY > 0 && e.values.scenePhase == .active && h > 0 && !e.path.contains("TabView") ? 34 : 0
                k.draw(CGRect(x: r.minX, y: isBottom ? r.minY : r.minY + h, width: r.width, height: r.height - h - home), o)
                bar.draw(CGRect(x: r.minX + (r.width - s.width) / 2, y: isBottom ? r.maxY - h - home : r.minY, width: s.width, height: h), o)
            })]
        }
    }
    // Verhalten
    public func id<ID: Hashable>(_ id: ID) -> some View { _env { $0.path += "/id:\(id)" } }
    public func tag<V: Hashable>(_ tag: V) -> some View { _trait { _ in var t = _Traits(); t.tag = AnyHashable(tag); return t } }
    public func disabled(_ disabled: Bool) -> some View { _env { if disabled { $0.values.isEnabled = false } } }
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View { _env { $0.values[keyPath: keyPath] = value } }
    public func environment<T: AnyObject & Observable>(_ object: T?) -> some View { _env { $0.objects[ObjectIdentifier(T.self)] = object } }
    public func onAppear(perform action: (() -> Void)? = nil) -> some View { _run("appear") { action?() } }
    public func onDisappear(perform action: (() -> Void)? = nil) -> some View { _same }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V, V) -> Void) -> some View { initial ? _run("change") { action(value, value) } : _same }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some View { _same }
    public func task(priority: TaskPriority = .userInitiated, _ action: @escaping @Sendable @MainActor () async -> Void) -> some View { _run("task") { await action() } }
    public func task<T: Equatable>(id value: T, priority: TaskPriority = .userInitiated, _ action: @escaping @Sendable @MainActor () async -> Void) -> some View { _run("task\(value)") { await action() } }
    public func refreshable(action: @escaping @Sendable @MainActor () async -> Void) -> some View { _same }
    public func animation(_ animation: Animation?, value: some Equatable) -> some View { _same }
    public func transition(_ t: AnyTransition) -> some View { _same }
    public func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View { _same }
    public func allowsHitTesting(_ enabled: Bool) -> some View { _same }
    public func gesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _same }
    public func simultaneousGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _same }
    public func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View { _same }
    public func onTapGesture(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local, perform action: @escaping (CGPoint) -> Void) -> some View { _same }
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some View { _same }
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View { _env { e in e.button = { c, e in let own = e.at(String(describing: S.self)); _Runtime.bind(style, own); return _Runtime.scoped(own) { style.makeBody(configuration: c)._nodes(own) } } } }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View { _env { e in e.button = { c, e in c.label._nodes(e) } } }
    public func buttonRepeatBehavior(_ behavior: ButtonRepeatBehavior) -> some View { _same }
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View { _env { e in e.label = { c, e in style.makeBody(configuration: c)._nodes(e) } } }
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View { _env { $0.segmented = S.self == SegmentedPickerStyle.self } }
    public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View { _same }
    // Listen und Blättern
    public func listStyle<S: ListStyle>(_ style: S) -> some View { _same }
    public func listRowBackground<V: View>(_ view: V?) -> some View { AnyView { e in
        let nodes = self._nodes(e), color = view as? Color
        return nodes.map { n in if let s = n as? _SectionNode { s.rowColor = s.rowColor ?? color; return s }; let w = _Wrap(n); w.extra.rowBackground = color; return w }
    } }
    public func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge? = nil) -> some View { _same }
    public func listRowInsets(_ insets: EdgeInsets?) -> some View { _same }
    public func deleteDisabled(_ isDisabled: Bool) -> some View { _same }
    public func scrollContentBackground(_ visibility: Visibility) -> some View { _same }
    public func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View { _same }
    public func searchable(text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View { searchable(text: text, placement: placement, prompt: prompt) }
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View { _trait { _ in var t = _Traits(); t.search = text.wrappedValue.isEmpty ? prompt.text : text.wrappedValue; return t } }
    // Navigation
    public func navigationTitle(_ titleKey: LocalizedStringKey) -> some View { _trait { _ in var t = _Traits(); t.title = titleKey.text; return t } }
    @_disfavoredOverload public func navigationTitle<S: StringProtocol>(_ title: S) -> some View { _trait { _ in var t = _Traits(); t.title = String(title); return t } }
    public func navigationBarTitleDisplayMode(_ displayMode: NavigationBarItem.TitleDisplayMode) -> some View { _trait { _ in var t = _Traits(); t.inline = displayMode == .inline; return t } }
    public func navigationDestination<D: Hashable, C: View>(for data: D.Type, @ViewBuilder destination: @escaping (D) -> C) -> some View { _same }
    public func navigationDestination<V: View>(isPresented: Binding<Bool>, @ViewBuilder destination: () -> V) -> some View { _same }
    public func navigationDestination<D: Hashable, C: View>(item: Binding<D?>, @ViewBuilder destination: @escaping (D) -> C) -> some View { _same }
    public func toolbar<C: ToolbarContent>(@ToolbarContentBuilder content: () -> C) -> some View { let c = content(); return _trait { e in var t = _Traits(), i = e; i.hidesLabel = true; i.button = nil; i.font = .body; t.toolbar = c._items(i); return t } }
    public func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _trait { _ in var t = _Traits(); t.hidesBar = visibility == .hidden; return t } }
    public func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> some View { _same }
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> some View { let v = label(); return _trait { e in var i = e; i.axis = 9; i.font = .caption2; i.color = nil; i.imageScale = 1.8; var t = _Traits(); t.tab = v._nodes(i); return t } }
    // Dialoge
    private func present<C: View>(_ isOn: Bool, _ c: @escaping () -> C) -> AnyView { AnyView { e in if isOn { _Runtime.presented.append((e.path + "/sheet", { c()._nodes($0) })) }; return self._nodes(e) } }
    public func sheet<Item: Identifiable, C: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> C) -> some View { present(item.wrappedValue != nil) { content(item.wrappedValue!) } }
    public func sheet<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View { present(isPresented.wrappedValue, content) }
    public func fullScreenCover<Item: Identifiable, C: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> C) -> some View { present(item.wrappedValue != nil) { content(item.wrappedValue!) } }
    public func fullScreenCover<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View { present(isPresented.wrappedValue, content) }
    public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View { _same }
    public func confirmationDialog<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { _same }
    public func confirmationDialog<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _same }
    public func alert<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { _same }
    public func alert<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _same }
    public func alert<Item: Identifiable>(item: Binding<Item?>, content: (Item) -> Alert) -> some View { _same }
    public func fileExporter<D: FileDocument>(isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil, onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View { _same }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View { _same }
    // Bedienungshilfen
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { _same }
    public func accessibilityLabel(_ label: Text) -> some View { _same }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> some View { _same }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View { _same }
    public func accessibilityValue(_ value: Text) -> some View { _same }
    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> some View { _same }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S) -> some View { _same }
    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> some View { _same }
    @_disfavoredOverload public func accessibilityHint<S: StringProtocol>(_ hint: S) -> some View { _same }
    public func accessibilityHidden(_ hidden: Bool) -> some View { _same }
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> some View { _same }
    public func accessibilityIdentifier(_ identifier: String) -> some View { _same }
    public func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View { _same }
}
