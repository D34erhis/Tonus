// MARK: Container

public struct VStack<Content: View>: _Primitive { public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {} }
public struct HStack<Content: View>: _Primitive { public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {} }
public struct ZStack<Content: View>: _Primitive { public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {} }
public struct LazyVStack<Content: View>: _Primitive { public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: Int = 0, @ViewBuilder content: () -> Content) {} }
public struct Group<Content> {}
extension Group: View where Content: View { public init(@ViewBuilder content: () -> Content) {}; public var body: Never { fatalError() } }
public struct Spacer: _Primitive { public init(minLength: CGFloat? = nil) {} }
public struct ScrollView<Content: View>: _Primitive { public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) {} }
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content> {}
extension ForEach: View where Content: View { public var body: Never { fatalError() } }
extension ForEach where Content: View {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) {}
}
extension ForEach where ID == Data.Element.ID, Content: View, Data.Element: Identifiable {
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {}
}
extension ForEach where Data == Range<Int>, ID == Int, Content: View {
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) {}
}
public struct IdentifiedBindings<C: RandomAccessCollection & MutableCollection>: RandomAccessCollection where C.Element: Identifiable {
    public typealias Index = C.Index
    public struct Element: Identifiable { public var id: C.Element.ID { fatalError() }; public var binding: Binding<C.Element> { fatalError() } }
    public var startIndex: C.Index { fatalError() }
    public var endIndex: C.Index { fatalError() }
    public func index(after i: C.Index) -> C.Index { fatalError() }
    public func index(before i: C.Index) -> C.Index { fatalError() }
    public subscript(i: C.Index) -> Element { fatalError() }
}
extension ForEach where Content: View {
    public init<C>(_ data: Binding<C>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content) where Data == IdentifiedBindings<C>, ID == C.Element.ID, C: MutableCollection & RandomAccessCollection, C.Element: Identifiable {}
}
@MainActor public protocol DynamicViewContent: View {}
extension ForEach: DynamicViewContent where Content: View {}
extension DynamicViewContent {
    public func onDelete(perform action: ((IndexSet) -> Void)?) -> some DynamicViewContent { _Dynamic() }
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> some DynamicViewContent { _Dynamic() }
}
struct _Dynamic: _Primitive, DynamicViewContent {}
extension MutableCollection where Self: RangeReplaceableCollection {
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {}
}
extension RangeReplaceableCollection { public mutating func remove(atOffsets offsets: IndexSet) {} }

public struct List<SelectionValue, Content: View>: _Primitive {}
extension List where SelectionValue == Never { public init(@ViewBuilder content: () -> Content) {} }
public struct Form<Content: View>: _Primitive { public init(@ViewBuilder content: () -> Content) {} }
public struct Section<Parent, Content, Footer> {}
extension Section: View where Parent: View, Content: View, Footer: View { public var body: Never { fatalError() } }
extension Section where Parent: View, Content: View, Footer: View { public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent, @ViewBuilder footer: () -> Footer) {} }
extension Section where Parent == EmptyView, Content: View, Footer: View { public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {} }
extension Section where Parent: View, Content: View, Footer == EmptyView { public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {} }
extension Section where Parent == EmptyView, Content: View, Footer == EmptyView { public init(@ViewBuilder content: () -> Content) {} }
extension Section where Parent == Text, Content: View, Footer == EmptyView {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {}
}
public struct DisclosureGroup<Label: View, Content: View>: _Primitive { public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) {} }
extension DisclosureGroup where Label == Text { public init(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) {} }

// MARK: Navigation

public struct NavigationPath: Equatable { public init() {}; public mutating func append<V: Hashable>(_ value: V) {}; public mutating func removeLast(_ k: Int = 1) {}; public var isEmpty: Bool { true }; public var count: Int { 0 } }
public struct NavigationStack<Data, Root: View>: _Primitive {}
extension NavigationStack where Data == NavigationPath {
    public init(@ViewBuilder root: () -> Root) {}
    public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) {}
}
public struct NavigationLink<Label: View, Destination: View>: _Primitive { public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) {} }
extension NavigationLink where Destination == Never {
    public init<P: Hashable>(value: P?, @ViewBuilder label: () -> Label) {}
    public init<P: Hashable>(_ titleKey: LocalizedStringKey, value: P?) where Label == Text {}
    @_disfavoredOverload public init<S: StringProtocol, P: Hashable>(_ title: S, value: P?) where Label == Text {}
}
public struct TabView<SelectionValue: Hashable, Content: View>: _Primitive { public init(selection: Binding<SelectionValue>?, @ViewBuilder content: () -> Content) {} }

public protocol ToolbarContent { associatedtype Body: ToolbarContent; @ToolbarContentBuilder @MainActor var body: Body { get } }
extension Never: ToolbarContent {}
public protocol _ToolbarPrimitive: ToolbarContent where Body == Never {}
public struct ToolbarItemPlacement: Sendable { public static let automatic = ToolbarItemPlacement(), principal = ToolbarItemPlacement(), confirmationAction = ToolbarItemPlacement(), cancellationAction = ToolbarItemPlacement(), topBarLeading = ToolbarItemPlacement(), topBarTrailing = ToolbarItemPlacement(), bottomBar = ToolbarItemPlacement(), keyboard = ToolbarItemPlacement(), primaryAction = ToolbarItemPlacement() }
public struct ToolbarItem<ID, Content: View>: _ToolbarPrimitive { @ToolbarContentBuilder public var body: Never { fatalError() } }
extension ToolbarItem where ID == () { public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {} }
public struct ToolbarItemGroup<Content: View>: _ToolbarPrimitive { public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {}; public var body: Never { fatalError() } }
public struct _ToolbarTuple<T>: _ToolbarPrimitive { public var body: Never { fatalError() } }
extension Optional: ToolbarContent where Wrapped: ToolbarContent { public var body: Never { fatalError() } }
extension _ConditionalContent: ToolbarContent where A: ToolbarContent, B: ToolbarContent { public var body: Never { fatalError() } }
@resultBuilder public enum ToolbarContentBuilder {
    public static func buildExpression<C: ToolbarContent>(_ content: C) -> C { content }
    public static func buildBlock<C: ToolbarContent>(_ content: C) -> C { content }
    @_disfavoredOverload public static func buildBlock<each C: ToolbarContent>(_ content: repeat each C) -> _ToolbarTuple<(repeat each C)> { fatalError() }
    public static func buildIf<C: ToolbarContent>(_ content: C?) -> C? { content }
    public static func buildEither<A: ToolbarContent, B: ToolbarContent>(first: A) -> _ConditionalContent<A, B> { fatalError() }
    public static func buildEither<A: ToolbarContent, B: ToolbarContent>(second: B) -> _ConditionalContent<A, B> { fatalError() }
}
public struct ToolbarPlacement: Sendable { public static let navigationBar = ToolbarPlacement(), tabBar = ToolbarPlacement(), automatic = ToolbarPlacement() }
public enum Visibility: Hashable, Sendable { case automatic, visible, hidden }

// MARK: Bedienelemente

public struct ButtonRole: Equatable, Sendable { public static let destructive = ButtonRole(), cancel = ButtonRole() }
public struct Button<Label: View>: _Primitive {
    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {}
    public init(role: ButtonRole?, action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {}
}
extension Button where Label == Text {
    public init(_ titleKey: LocalizedStringKey, action: @escaping @MainActor () -> Void) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, action: @escaping @MainActor () -> Void) {}
    public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping @MainActor () -> Void) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) {}
}
extension Button where Label == SwiftUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, systemImage: String, action: @escaping @MainActor () -> Void) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage: String, action: @escaping @MainActor () -> Void) {}
    public init(_ titleKey: LocalizedStringKey, systemImage: String, role: ButtonRole?, action: @escaping @MainActor () -> Void) {}
}
public struct EditButton: _Primitive { public init() {} }
public struct Label<Title: View, Icon: View>: _Primitive { public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {} }
extension Label where Title == Text, Icon == Image {
    public init(_ titleKey: LocalizedStringKey, systemImage name: String) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage name: String) {}
}
@MainActor @preconcurrency public protocol LabelStyle { associatedtype Body: View; @ViewBuilder func makeBody(configuration: Configuration) -> Body; typealias Configuration = LabelStyleConfiguration }
public struct LabelStyleConfiguration { public struct Title: _Primitive {}; public struct Icon: _Primitive {}; public var title: Title { fatalError() }; public var icon: Icon { fatalError() } }
@MainActor @preconcurrency public protocol ButtonStyle { associatedtype Body: View; @ViewBuilder func makeBody(configuration: Configuration) -> Body; typealias Configuration = ButtonStyleConfiguration }
public struct ButtonStyleConfiguration { public struct Label: _Primitive {}; public let role: ButtonRole?; public let label: Label; public let isPressed: Bool }
@MainActor @preconcurrency public protocol PrimitiveButtonStyle {}
public struct PlainButtonStyle: PrimitiveButtonStyle { public init() {} }
extension PrimitiveButtonStyle where Self == PlainButtonStyle { public static var plain: PlainButtonStyle { fatalError() } }
public struct Menu<Label: View, Content: View>: _Primitive { public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {} }
public struct Link<Label: View>: _Primitive {}
extension Link where Label == Text { public init(_ titleKey: LocalizedStringKey, destination: URL) {}; @_disfavoredOverload public init<S: StringProtocol>(_ title: S, destination: URL) {} }
public struct ShareLink<Label: View>: _Primitive {}
extension ShareLink where Label == SwiftUI.Label<Text, Image> { public init(_ titleKey: LocalizedStringKey, item: URL) {} }
public struct Toggle<Label: View>: _Primitive { public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {} }
extension Toggle where Label == Text { public init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {}; @_disfavoredOverload public init<S: StringProtocol>(_ title: S, isOn: Binding<Bool>) {} }
extension Toggle where Label == SwiftUI.Label<Text, Image> { public init(_ titleKey: LocalizedStringKey, systemImage: String, isOn: Binding<Bool>) {} }
public struct Slider<Label: View, ValueLabel: View>: _Primitive {}
extension Slider where Label == EmptyView, ValueLabel == EmptyView {
    public init<V: BinaryFloatingPoint>(value: Binding<V>, in bounds: ClosedRange<V> = 0 ... 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) where V.Stride: BinaryFloatingPoint {}
    public init<V: BinaryFloatingPoint>(value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) where V.Stride: BinaryFloatingPoint {}
}
public struct Stepper<Label: View>: _Primitive {}
extension Stepper where Label == Text {
    public init<V: Strideable>(_ titleKey: LocalizedStringKey, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) {}
    @_disfavoredOverload public init<S: StringProtocol, V: Strideable>(_ title: S, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) {}
}
public struct TextField<Label: View>: _Primitive {}
extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>) {}
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, axis: Axis) {}
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text?) {}
}
public struct SecureField<Label: View>: _Primitive {}
extension SecureField where Label == Text { public init(_ titleKey: LocalizedStringKey, text: Binding<String>) {} }
public struct TextEditor: _Primitive { public init(text: Binding<String>) {} }
public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: _Primitive { public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {} }
extension Picker where Label == Text { public init(_ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {}; @_disfavoredOverload public init<S: StringProtocol>(_ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {} }
public struct DatePickerComponents: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let hourAndMinute = DatePickerComponents(rawValue: 1), date = DatePickerComponents(rawValue: 2) }
public struct DatePicker<Label: View>: _Primitive {}
extension DatePicker where Label == Text {
    public init(_ titleKey: LocalizedStringKey, selection: Binding<Date>, displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {}
    public init(_ titleKey: LocalizedStringKey, selection: Binding<Date>, in range: PartialRangeThrough<Date>, displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {}
}
public struct LabeledContent<Label, Content> {}
extension LabeledContent: View where Label: View, Content: View { public var body: Never { fatalError() } }
extension LabeledContent where Label == Text, Content == Text { public init<S: StringProtocol>(_ titleKey: LocalizedStringKey, value: S) {}; @_disfavoredOverload public init<S1: StringProtocol, S2: StringProtocol>(_ title: S1, value: S2) {} }
public struct ProgressView<Label: View, CurrentValueLabel: View>: _Primitive {}
extension ProgressView where CurrentValueLabel == EmptyView { public init() where Label == EmptyView {}; public init<V: BinaryFloatingPoint>(value: V?, total: V = 1) where Label == EmptyView {} }
extension ProgressView { public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label, @ViewBuilder currentValueLabel: () -> CurrentValueLabel) {} }

public protocol TimelineSchedule { associatedtype Entries }
public struct PeriodicTimelineSchedule: TimelineSchedule { public typealias Entries = [Date] }
public struct AnimationTimelineSchedule: TimelineSchedule { public typealias Entries = [Date] }
extension TimelineSchedule where Self == PeriodicTimelineSchedule { public static func periodic(from startDate: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule { fatalError() } }
extension TimelineSchedule where Self == AnimationTimelineSchedule { public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule { fatalError() } }
public struct TimelineView<Schedule: TimelineSchedule, Content> { public struct Context { public let date: Date } }
public typealias TimelineViewDefaultContext = TimelineView<PeriodicTimelineSchedule, Never>.Context
extension TimelineView: View where Content: View { public init(_ schedule: Schedule, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) {}; public var body: Never { fatalError() } }

public struct Alert {
    public struct Button { public static func `default`(_ label: Text, action: (() -> Void)? = {}) -> Button { fatalError() }; public static func cancel(_ label: Text, action: (() -> Void)? = {}) -> Button { fatalError() } }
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
extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace { public static var local: LocalCoordinateSpace { fatalError() } }

// MARK: Bedienungshilfen

public struct AccessibilityTraits: SetAlgebra, Sendable {
    public init() {}
    public static let isButton = AccessibilityTraits(), isHeader = AccessibilityTraits(), isSelected = AccessibilityTraits(), isImage = AccessibilityTraits(), updatesFrequently = AccessibilityTraits()
    public func contains(_ member: AccessibilityTraits) -> Bool { false }
    public func union(_ other: AccessibilityTraits) -> AccessibilityTraits { self }
    public func intersection(_ other: AccessibilityTraits) -> AccessibilityTraits { self }
    public func symmetricDifference(_ other: AccessibilityTraits) -> AccessibilityTraits { self }
    public mutating func insert(_ newMember: AccessibilityTraits) -> (inserted: Bool, memberAfterInsert: AccessibilityTraits) { fatalError() }
    public mutating func remove(_ member: AccessibilityTraits) -> AccessibilityTraits? { nil }
    public mutating func update(with newMember: AccessibilityTraits) -> AccessibilityTraits? { nil }
    public mutating func formUnion(_ other: AccessibilityTraits) {}
    public mutating func formIntersection(_ other: AccessibilityTraits) {}
    public mutating func formSymmetricDifference(_ other: AccessibilityTraits) {}
}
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

@MainActor public class UIHostingController<Content: View>: UIViewController { public init(rootView: Content) { super.init() }; public var rootView: Content { fatalError() } }
@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never {
    associatedtype UIViewType: UIView
    associatedtype Coordinator = Void
    func makeUIView(context: Context) -> UIViewType
    func updateUIView(_ uiView: UIViewType, context: Context)
    static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator)
    func makeCoordinator() -> Coordinator
    typealias Context = UIViewRepresentableContext<Self>
}
extension UIViewRepresentable { public static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator) {}; public var body: Never { fatalError() } }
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
extension UIViewControllerRepresentable { public var body: Never { fatalError() } }
@MainActor public struct UIViewControllerRepresentableContext<R: UIViewControllerRepresentable> { public let coordinator: R.Coordinator }

// MARK: App

@MainActor @preconcurrency public protocol Scene { associatedtype Body: Scene; @SceneBuilder var body: Body { get } }
extension Never: Scene {}
@resultBuilder public enum SceneBuilder { public static func buildBlock<C: Scene>(_ content: C) -> C { content } }
public struct WindowGroup<Content: View>: Scene { public init(@ViewBuilder content: () -> Content) {}; public var body: Never { fatalError() } }
@MainActor @preconcurrency public protocol App { associatedtype Body: Scene; @SceneBuilder var body: Body { get }; init() }
extension App { public static func main() {} }
