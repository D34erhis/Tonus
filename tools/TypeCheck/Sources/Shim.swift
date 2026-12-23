import Foundation

// Teile von Foundation, die es nur auf Apple-Plattformen gibt.
extension String {
    struct LocalizationValue: ExpressibleByStringInterpolation {
        init(stringLiteral value: String) {}
        init(stringInterpolation: StringInterpolation) {}
        struct StringInterpolation: StringInterpolationProtocol {
            init(literalCapacity: Int, interpolationCount: Int) {}
            mutating func appendLiteral(_ literal: String) {}
            mutating func appendInterpolation(_ value: String) {}
            mutating func appendInterpolation(_ value: Int) {}
            mutating func appendInterpolation(_ value: Double) {}
        }
    }

    init(localized key: LocalizationValue, comment: StaticString? = nil) { self = "" }
}

struct FileProtectionType: Hashable, Sendable { static let complete = FileProtectionType(), completeUnlessOpen = FileProtectionType(), completeUntilFirstUserAuthentication = FileProtectionType() }
extension FileAttributeKey { static let protectionKey = FileAttributeKey(rawValue: "protection") }

extension URL {
    struct BookmarkCreationOptions: OptionSet { let rawValue: UInt; static let minimalBookmark = BookmarkCreationOptions(rawValue: 1) }
    init(resolvingBookmarkData data: Data, bookmarkDataIsStale: inout Bool) throws { fatalError() }
    func bookmarkData(options: BookmarkCreationOptions = []) throws -> Data { Data() }
    func startAccessingSecurityScopedResource() -> Bool { false }
    func stopAccessingSecurityScopedResource() {}
}

final class NSFileCoordinator {
    struct ReadingOptions: OptionSet { let rawValue: UInt; static let withoutChanges = ReadingOptions(rawValue: 1) }
    struct WritingOptions: OptionSet { let rawValue: UInt; static let forReplacing = WritingOptions(rawValue: 1), forDeleting = WritingOptions(rawValue: 2) }
    func coordinate(readingItemAt url: URL, options: ReadingOptions, error: UnsafeMutablePointer<NSError?>?, byAccessor: (URL) -> Void) {}
    func coordinate(writingItemAt url: URL, options: WritingOptions, error: UnsafeMutablePointer<NSError?>?, byAccessor: (URL) -> Void) {}
}
