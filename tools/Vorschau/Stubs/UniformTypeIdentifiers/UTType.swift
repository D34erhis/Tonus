@_exported import Foundation

public struct UTType: Hashable, Sendable {
    public static let data = UTType(), json = UTType(), commaSeparatedText = UTType(), folder = UTType(), image = UTType()
    public init?(filenameExtension: String) { return nil }
    init() {}
}
