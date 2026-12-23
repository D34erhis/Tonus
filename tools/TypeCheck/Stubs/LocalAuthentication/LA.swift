@_exported import Foundation
public enum LAPolicy: Int, Sendable { case deviceOwnerAuthenticationWithBiometrics = 1, deviceOwnerAuthentication }
public class LAContext: NSObject { public override init() {}; public func canEvaluatePolicy(_ policy: LAPolicy, error: UnsafeMutablePointer<NSError?>?) -> Bool { false }; public func evaluatePolicy(_ policy: LAPolicy, localizedReason: String) async throws -> Bool { false } }
