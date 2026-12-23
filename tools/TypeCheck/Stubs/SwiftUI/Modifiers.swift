public protocol ViewModifier { associatedtype Body: View; @ViewBuilder @MainActor func body(content: Content) -> Body; typealias Content = _ViewModifier_Content<Self> }
public struct _ViewModifier_Content<M: ViewModifier>: _Primitive {}
public protocol ListStyle {}
public struct InsetGroupedListStyle: ListStyle {}
extension ListStyle where Self == InsetGroupedListStyle { public static var insetGrouped: InsetGroupedListStyle { fatalError() } }
public protocol PickerStyle {}
public struct SegmentedPickerStyle: PickerStyle {}
extension PickerStyle where Self == SegmentedPickerStyle { public static var segmented: SegmentedPickerStyle { fatalError() } }
public protocol DatePickerStyle {}
public struct GraphicalDatePickerStyle: DatePickerStyle {}
extension DatePickerStyle where Self == GraphicalDatePickerStyle { public static var graphical: GraphicalDatePickerStyle { fatalError() } }
public struct ScrollDismissesKeyboardMode: Sendable { public static let interactively = ScrollDismissesKeyboardMode(), immediately = ScrollDismissesKeyboardMode() }
public struct PresentationDetent: Hashable, Sendable { public static let medium = PresentationDetent(), large = PresentationDetent(); public static func height(_ h: CGFloat) -> PresentationDetent { PresentationDetent() }; public static func fraction(_ f: CGFloat) -> PresentationDetent { PresentationDetent() } }
public struct SearchFieldPlacement: Sendable { public enum NavigationBarDrawerDisplayMode: Sendable { case automatic, always }; public static func navigationBarDrawer(displayMode: NavigationBarDrawerDisplayMode) -> SearchFieldPlacement { SearchFieldPlacement() }; public static let automatic = SearchFieldPlacement() }
public struct ButtonRepeatBehavior: Hashable, Sendable { public static let enabled = ButtonRepeatBehavior(), disabled = ButtonRepeatBehavior() }
public struct SafeAreaRegions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let all = SafeAreaRegions(rawValue: 1), keyboard = SafeAreaRegions(rawValue: 2) }
public enum NavigationBarItem { public enum TitleDisplayMode: Sendable { case automatic, inline, large } }
public struct SubmitTriggers: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let text = SubmitTriggers(rawValue: 1) }

extension View {
    var _m: _Mod<Self> { _Mod() }
    public func modifier<T: ViewModifier>(_ modifier: T) -> some View { _m }
    // Aussehen
    public func font(_ font: Font?) -> some View { _m }
    public func fontWeight(_ weight: Font.Weight?) -> some View { _m }
    public func monospacedDigit() -> some View { _m }
    public func imageScale(_ scale: Image.Scale) -> some View { _m }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View { _m }
    public func tint(_ tint: Color?) -> some View { _m }
    public func opacity(_ opacity: Double) -> some View { _m }
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _m }
    @_disfavoredOverload public func background<V: View>(_ background: V, alignment: Alignment = .center) -> some View { _m }
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _m }
    public func background<S: ShapeStyle, T: InsettableShape>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { _m }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _m }
    @_disfavoredOverload public func overlay<O: View>(_ overlay: O, alignment: Alignment = .center) -> some View { _m }
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View { _m }
    public func clipped(antialiased: Bool = false) -> some View { _m }
    public func preferredColorScheme(_ colorScheme: ColorScheme?) -> some View { _m }
    public func contentTransition(_ transition: ContentTransition) -> some View { _m }
    public func labelsHidden() -> some View { _m }
    // Text
    public func lineLimit(_ number: Int?) -> some View { _m }
    public func lineLimit(_ limit: ClosedRange<Int>) -> some View { _m }
    public func minimumScaleFactor(_ factor: CGFloat) -> some View { _m }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View { _m }
    public func keyboardType(_ type: UIKeyboardType) -> some View { _m }
    public func textContentType(_ type: UITextContentType?) -> some View { _m }
    public func onSubmit(of triggers: SubmitTriggers = .text, _ action: @escaping () -> Void) -> some View { _m }
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View { _m }
    // Maße
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { _m }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { _m }
    public func padding(_ insets: EdgeInsets) -> some View { _m }
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { _m }
    public func padding(_ length: CGFloat) -> some View { _m }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { _m }
    public func fixedSize() -> some View { _m }
    public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { _m }
    public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> some View { _m }
    public func scaledToFill() -> some View { _m }
    public func scaledToFit() -> some View { _m }
    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View { _m }
    public func rotation3DEffect(_ angle: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, anchorZ: CGFloat = 0, perspective: CGFloat = 1) -> some View { _m }
    public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { _m }
    public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { _m }
    public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { _m }
    // Verhalten
    public func id<ID: Hashable>(_ id: ID) -> some View { _m }
    public func tag<V: Hashable>(_ tag: V) -> some View { _m }
    public func disabled(_ disabled: Bool) -> some View { _m }
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View { _m }
    public func environment<T: AnyObject & Observable>(_ object: T?) -> some View { _m }
    public func onAppear(perform action: (() -> Void)? = nil) -> some View { _m }
    public func onDisappear(perform action: (() -> Void)? = nil) -> some View { _m }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V, V) -> Void) -> some View { _m }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some View { _m }
    public func task(priority: TaskPriority = .userInitiated, _ action: @escaping @Sendable @MainActor () async -> Void) -> some View { _m }
    public func task<T: Equatable>(id value: T, priority: TaskPriority = .userInitiated, _ action: @escaping @Sendable @MainActor () async -> Void) -> some View { _m }
    public func refreshable(action: @escaping @Sendable @MainActor () async -> Void) -> some View { _m }
    public func animation(_ animation: Animation?, value: some Equatable) -> some View { _m }
    public func transition(_ t: AnyTransition) -> some View { _m }
    public func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View { _m }
    public func allowsHitTesting(_ enabled: Bool) -> some View { _m }
    public func gesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _m }
    public func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View { _m }
    public func onTapGesture(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local, perform action: @escaping (CGPoint) -> Void) -> some View { _m }
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some View { _m }
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View { _m }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View { _m }
    public func buttonRepeatBehavior(_ behavior: ButtonRepeatBehavior) -> some View { _m }
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View { _m }
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View { _m }
    public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View { _m }
    // Listen und Blättern
    public func listStyle<S: ListStyle>(_ style: S) -> some View { _m }
    public func listRowBackground<V: View>(_ view: V?) -> some View { _m }
    public func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge? = nil) -> some View { _m }
    public func listRowInsets(_ insets: EdgeInsets?) -> some View { _m }
    public func deleteDisabled(_ isDisabled: Bool) -> some View { _m }
    public func scrollContentBackground(_ visibility: Visibility) -> some View { _m }
    public func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View { _m }
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View { _m }
    // Navigation
    public func navigationTitle(_ titleKey: LocalizedStringKey) -> some View { _m }
    @_disfavoredOverload public func navigationTitle<S: StringProtocol>(_ title: S) -> some View { _m }
    public func navigationBarTitleDisplayMode(_ displayMode: NavigationBarItem.TitleDisplayMode) -> some View { _m }
    public func navigationDestination<D: Hashable, C: View>(for data: D.Type, @ViewBuilder destination: @escaping (D) -> C) -> some View { _m }
    public func navigationDestination<V: View>(isPresented: Binding<Bool>, @ViewBuilder destination: () -> V) -> some View { _m }
    public func navigationDestination<D: Hashable, C: View>(item: Binding<D?>, @ViewBuilder destination: @escaping (D) -> C) -> some View { _m }
    public func toolbar<C: ToolbarContent>(@ToolbarContentBuilder content: () -> C) -> some View { _m }
    public func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _m }
    public func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> some View { _m }
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> some View { _m }
    // Dialoge
    public func sheet<Item: Identifiable, C: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> C) -> some View { _m }
    public func sheet<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View { _m }
    public func fullScreenCover<Item: Identifiable, C: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> C) -> some View { _m }
    public func fullScreenCover<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View { _m }
    public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View { _m }
    public func confirmationDialog<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { _m }
    public func confirmationDialog<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _m }
    public func alert<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { _m }
    public func alert<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _m }
    public func alert<Item: Identifiable>(item: Binding<Item?>, content: (Item) -> Alert) -> some View { _m }
    public func fileExporter<D: FileDocument>(isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil, onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View { _m }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View { _m }
    // Bedienungshilfen
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { _m }
    public func accessibilityLabel(_ label: Text) -> some View { _m }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> some View { _m }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View { _m }
    public func accessibilityValue(_ value: Text) -> some View { _m }
    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> some View { _m }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S) -> some View { _m }
    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> some View { _m }
    @_disfavoredOverload public func accessibilityHint<S: StringProtocol>(_ hint: S) -> some View { _m }
    public func accessibilityHidden(_ hidden: Bool) -> some View { _m }
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> some View { _m }
    public func accessibilityIdentifier(_ identifier: String) -> some View { _m }
    public func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View { _m }
}
