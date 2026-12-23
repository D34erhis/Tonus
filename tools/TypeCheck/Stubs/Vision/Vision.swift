@_exported import CoreGraphics
public typealias VNConfidence = Float
public class VNRequest: NSObject { public override init() {} }
public class VNObservation: NSObject { public var confidence: VNConfidence { 0 } }
public class VNClassificationObservation: VNObservation { public var identifier: String { "" } }
public class VNRectangleObservation: VNObservation { public var boundingBox: CGRect { .zero } }
public class VNSaliencyImageObservation: VNObservation { public var salientObjects: [VNRectangleObservation]? { nil } }
public class VNRecognizedText: NSObject { public var string: String { "" }; public var confidence: VNConfidence { 0 } }
public class VNRecognizedTextObservation: VNRectangleObservation { public func topCandidates(_ n: Int) -> [VNRecognizedText] { [] } }
public class VNFeaturePrintObservation: VNObservation, NSSecureCoding {
    public static var supportsSecureCoding: Bool { true }
    public func encode(with coder: NSCoder) {}
    public required init?(coder: NSCoder) { nil }
    public func computeDistance(_ outDistance: UnsafeMutablePointer<Float>, to featurePrint: VNFeaturePrintObservation) throws {}
}
public class VNClassifyImageRequest: VNRequest { public var results: [VNClassificationObservation]? { nil } }
public class VNGenerateObjectnessBasedSaliencyImageRequest: VNRequest { public var results: [VNSaliencyImageObservation]? { nil } }
public class VNGenerateImageFeaturePrintRequest: VNRequest { public var results: [VNFeaturePrintObservation]? { nil } }
public enum VNRequestTextRecognitionLevel: Int, Sendable { case accurate, fast }
public class VNRecognizeTextRequest: VNRequest { public var results: [VNRecognizedTextObservation]? { nil }; public var recognitionLevel = VNRequestTextRecognitionLevel.accurate; public var recognitionLanguages: [String] = []; public var usesLanguageCorrection = true }
public struct VNImageOption: Hashable, Sendable {}
public class VNImageRequestHandler: NSObject { public init(cgImage: CGImage, options: [VNImageOption: Any] = [:]) {}; public func perform(_ requests: [VNRequest]) throws {} }
