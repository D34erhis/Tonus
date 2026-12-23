@_exported import CoreGraphics
@_exported import Foundation
@_exported import UniformTypeIdentifiers

public struct Selector: Hashable, Sendable { public init(_ name: String) {} }

@MainActor open class UIResponder: NSObject {
    public override nonisolated init() { super.init() }
    @discardableResult open func resignFirstResponder() -> Bool { true }
}
@MainActor open class UIView: UIResponder {
    open class var layerClass: AnyClass { CALayer.self }
    public init(frame: CGRect) { super.init() }
    public convenience override nonisolated init() { fatalError() }
    open var layer: CALayer { fatalError() }
    open var backgroundColor: UIColor?
    open var isHidden = false
    open var frame = CGRect.zero
    open func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
}
open class CALayer: NSObject {}
@MainActor public class UIEvent: NSObject {}
@MainActor open class UIWindow: UIView {
    public weak var windowScene: UIWindowScene?
    public func makeKey() {}
    public init(windowScene: UIWindowScene) { super.init(frame: .zero) }
    public struct Level: RawRepresentable, Sendable {
        public var rawValue: CGFloat
        public init(rawValue: CGFloat) { self.rawValue = rawValue }
        public static let normal = Level(rawValue: 0), statusBar = Level(rawValue: 1000), alert = Level(rawValue: 2000)
        public static func + (l: Level, r: CGFloat) -> Level { l }
        public static func - (l: Level, r: CGFloat) -> Level { l }
    }
    public var windowLevel: Level = .normal
    public var rootViewController: UIViewController?
    public func makeKeyAndVisible() {}
}
@MainActor open class UIViewController: UIResponder {
    open var view: UIView! { get { nil } set {} }
    open var presentedViewController: UIViewController? { nil }
}
@MainActor open class UINavigationController: UIViewController {}
@MainActor public class UIScene: UIResponder {}
@MainActor public class UIWindowScene: UIScene { public var windows: [UIWindow] { [] } }
@MainActor public class UIScreen: NSObject {
    public static let main = UIScreen()
    public var scale: CGFloat { 3 }
    public var bounds: CGRect { CGRect(x: 0, y: 0, width: 393, height: 852) }
}
@MainActor public class UIApplication: UIResponder {
    public static let shared = UIApplication()
    public var isIdleTimerDisabled = false
    public var connectedScenes: Set<UIScene> { [] }
    public nonisolated static let openSettingsURLString = ""
    public func open(_ url: URL) {}
    @discardableResult public func sendAction(_ action: Selector, to target: Any?, from sender: Any?, for event: UIEvent?) -> Bool { false }
}
public enum UIUserInterfaceStyle: Int, Sendable { case unspecified, light, dark }
public class UITraitCollection: NSObject { public let userInterfaceStyle: UIUserInterfaceStyle; public init(_ style: UIUserInterfaceStyle) { userInterfaceStyle = style }; public init(preferredContentSizeCategory: UIContentSizeCategory) { userInterfaceStyle = .light } }
public class UIColor: NSObject, @unchecked Sendable {
    public var rgba: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 1)
    public var provider: ((UITraitCollection) -> UIColor)?
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { rgba = (red, green, blue, alpha) }
    public init(dynamicProvider: @escaping (UITraitCollection) -> UIColor) { provider = dynamicProvider }
    public static let clear = UIColor(red: 0, green: 0, blue: 0, alpha: 0)
}
public class UIImage: NSObject, @unchecked Sendable {
    public init?(data: Data) {}
    public init(cgImage: CGImage) {}
    public var size: CGSize { .zero }
    public var scale: CGFloat { 1 }
    public var cgImage: CGImage? { nil }
    public func draw(in rect: CGRect) {}
    public func jpegData(compressionQuality: CGFloat) -> Data? { nil }
}
public class UIGraphicsImageRendererFormat: NSObject { public override init() {}; public var scale: CGFloat = 1; public var opaque = false }
public class UIGraphicsImageRendererContext: NSObject {}
public class UIGraphicsImageRenderer: NSObject {
    public init(size: CGSize, format: UIGraphicsImageRendererFormat) {}
    public func image(actions: (UIGraphicsImageRendererContext) -> Void) -> UIImage { fatalError() }
}
@MainActor public class UIFeedbackGenerator: NSObject { public override nonisolated init() { super.init() }; public func prepare() {} }
@MainActor public class UIImpactFeedbackGenerator: UIFeedbackGenerator {
    public enum FeedbackStyle: Int, Sendable { case light, medium, heavy, soft, rigid }
    public init(style: FeedbackStyle) { super.init() }
    public func impactOccurred() {}
    public func impactOccurred(intensity: CGFloat) {}
}
@MainActor public class UINotificationFeedbackGenerator: UIFeedbackGenerator {
    public enum FeedbackType: Int, Sendable { case success, warning, error }
    public func notificationOccurred(_ type: FeedbackType) {}
}
@MainActor public class UIImagePickerController: UINavigationController {
    public enum SourceType: Int, Sendable { case photoLibrary, camera, savedPhotosAlbum }
    public struct InfoKey: Hashable, Sendable { public static let originalImage = InfoKey(), editedImage = InfoKey() }
    public static func isSourceTypeAvailable(_ type: SourceType) -> Bool { false }
    public var sourceType: SourceType = .camera
    public weak var delegate: (any UIImagePickerControllerDelegate & UINavigationControllerDelegate)?
    public override nonisolated init() { super.init() }
}
@MainActor public protocol UINavigationControllerDelegate: NSObjectProtocol {}
@MainActor public protocol UIImagePickerControllerDelegate: NSObjectProtocol {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any])
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController)
}
public enum UIKeyboardType: Int, Sendable { case `default`, numberPad, decimalPad }
public struct UITextContentType: Hashable, Sendable { public static let givenName = UITextContentType(), name = UITextContentType(), newPassword = UITextContentType(), password = UITextContentType() }

public struct UIContentSizeCategory: Hashable, Sendable { public init() {} }
public class UIFont: NSObject, @unchecked Sendable {
    public struct Weight: Hashable, Sendable { public static let regular = Weight(), semibold = Weight(), bold = Weight(), heavy = Weight() }
    public struct Width: Hashable, Sendable { public static let standard = Width(), expanded = Width() }
    public struct TextStyle: Hashable, Sendable { public static let largeTitle = TextStyle(), body = TextStyle() }
    public let pointSize: CGFloat
    init(_ s: CGFloat) { pointSize = s }
    public static func systemFont(ofSize size: CGFloat, weight: Weight, width: Width) -> UIFont { UIFont(size) }
    public static func systemFont(ofSize size: CGFloat, weight: Weight) -> UIFont { UIFont(size) }
    /// Von der Vorschau gesetzt: Breite eines Textes in der breiten Schrift.
    nonisolated(unsafe) public static var measure: (String, CGFloat) -> CGFloat = { CGFloat($0.count) * $1 * 0.68 }
}
public class UIFontMetrics: NSObject { public init(forTextStyle: UIFont.TextStyle) {}; public func scaledValue(for v: CGFloat, compatibleWith: UITraitCollection?) -> CGFloat { v } }
extension NSAttributedString.Key { public static let font = NSAttributedString.Key("font") }
extension NSAttributedString { public func size() -> CGSize { let f = length > 0 ? attribute(.font, at: 0, effectiveRange: nil) as? UIFont : nil; return CGSize(width: UIFont.measure(string, f?.pointSize ?? 17), height: 20) } }
@MainActor public class UINavigationBar: UIView { static let proxy = UINavigationBar(frame: .zero); public class func appearance() -> UINavigationBar { proxy }; public var largeTitleTextAttributes: [NSAttributedString.Key: Any]? }
