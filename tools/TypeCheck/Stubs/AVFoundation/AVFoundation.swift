@_exported import Foundation
import UIKit
public struct AVMediaType: Hashable, Sendable { public static let video = AVMediaType() }
public enum AVAuthorizationStatus: Int, Sendable { case notDetermined, restricted, denied, authorized }
public class AVCaptureInput: NSObject {}
public class AVCaptureOutput: NSObject {}
public class AVCaptureConnection: NSObject {}
public class AVCaptureDevice: NSObject, @unchecked Sendable {
    public struct DeviceType: Hashable, Sendable { public static let builtInWideAngleCamera = DeviceType() }
    public enum Position: Int, Sendable { case unspecified, back, front }
    public enum TorchMode: Int, Sendable { case off, on, auto }
    public enum FocusMode: Int, Sendable { case locked, autoFocus, continuousAutoFocus }
    public enum AutoFocusRangeRestriction: Int, Sendable { case none, near, far }
    public class Format: NSObject { public var videoMaxZoomFactor: CGFloat { 1 } }
    public class func authorizationStatus(for type: AVMediaType) -> AVAuthorizationStatus { .denied }
    public class func requestAccess(for type: AVMediaType) async -> Bool { false }
    public class func `default`(for type: AVMediaType) -> AVCaptureDevice? { nil }
    public class func `default`(_ deviceType: DeviceType, for mediaType: AVMediaType?, position: Position) -> AVCaptureDevice? { nil }
    public var hasTorch: Bool { false }
    public var torchMode: TorchMode = .off
    public var focusMode: FocusMode = .locked
    public var autoFocusRangeRestriction: AutoFocusRangeRestriction = .none
    public var isAutoFocusRangeRestrictionSupported: Bool { false }
    public func isFocusModeSupported(_ mode: FocusMode) -> Bool { false }
    public var videoZoomFactor: CGFloat = 1
    public var activeFormat: Format { fatalError() }
    public func lockForConfiguration() throws {}
    public func unlockForConfiguration() {}
}
public class AVCaptureDeviceInput: AVCaptureInput { public init(device: AVCaptureDevice) throws {} }
public class AVMetadataObject: NSObject { public struct ObjectType: Hashable, Sendable { public static let ean13 = ObjectType(), ean8 = ObjectType(), upce = ObjectType() } }
public class AVMetadataMachineReadableCodeObject: AVMetadataObject { public var stringValue: String? { nil } }
public protocol AVCaptureMetadataOutputObjectsDelegate: NSObjectProtocol { func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) }
public class AVCaptureMetadataOutput: AVCaptureOutput { public override init() {}; public func setMetadataObjectsDelegate(_ d: (any AVCaptureMetadataOutputObjectsDelegate)?, queue: DispatchQueue?) {}; public var metadataObjectTypes: [AVMetadataObject.ObjectType]! = []; public var availableMetadataObjectTypes: [AVMetadataObject.ObjectType] { [] } }
public class AVCaptureSession: NSObject, @unchecked Sendable {
    public struct Preset: Hashable, Sendable { public static let high = Preset(), photo = Preset() }
    public override init() {}
    public var sessionPreset: Preset = .high
    public var inputs: [AVCaptureInput] { [] }
    public func canAddInput(_ i: AVCaptureInput) -> Bool { false }
    public func addInput(_ i: AVCaptureInput) {}
    public func canAddOutput(_ o: AVCaptureOutput) -> Bool { false }
    public func addOutput(_ o: AVCaptureOutput) {}
    public func beginConfiguration() {}
    public func commitConfiguration() {}
    public func startRunning() {}
    public func stopRunning() {}
}
public struct AVLayerVideoGravity: Hashable, Sendable { public static let resizeAspectFill = AVLayerVideoGravity() }
public class AVCaptureVideoPreviewLayer: CALayer { public var session: AVCaptureSession?; public var videoGravity: AVLayerVideoGravity = .resizeAspectFill }
