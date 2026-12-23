@_exported import Foundation
public struct SymmetricKey: Sendable { public init<D: ContiguousBytes>(data: D) {} }
public enum AES { public enum GCM {
    public struct Nonce: Sendable {}
    public struct SealedBox: Sendable { public var combined: Data? { nil }; public init<D: DataProtocol>(combined: D) throws {} }
    public static func seal<P: DataProtocol>(_ message: P, using key: SymmetricKey, nonce: Nonce? = nil) throws -> SealedBox { fatalError() }
    public static func open(_ sealedBox: SealedBox, using key: SymmetricKey) throws -> Data { Data() }
} }
