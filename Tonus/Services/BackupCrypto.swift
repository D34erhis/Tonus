import CommonCrypto
import CryptoKit
import Foundation
import Security

enum BackupCryptoError: LocalizedError {
    case wrongPassword, damaged

    var errorDescription: String? {
        switch self {
        case .wrongPassword: String(localized: "Das Passwort stimmt nicht.")
        case .damaged: String(localized: "Die Datei ist beschädigt.")
        }
    }
}

/// Verschlüsselt Sicherungen mit AES-256-GCM. Der Schlüssel entsteht per PBKDF2 aus dem Passwort.
/// Aufbau: Kennung (8) · Runden (4) · Salz (16) · Nonce, Daten und Prüfwert.
enum BackupCrypto {
    private static let magic = Data("TONUSE01".utf8)
    private static let rounds: UInt32 = 310_000

    static func isEncrypted(_ data: Data) -> Bool { data.prefix(magic.count) == magic }

    static func encrypt(_ data: Data, password: String) throws -> Data {
        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard status == errSecSuccess else { throw BackupCryptoError.damaged }
        let sealed = try AES.GCM.seal(data, using: key(password, salt: salt, rounds: rounds))
        guard let combined = sealed.combined else { throw BackupCryptoError.damaged }
        var count = rounds.bigEndian
        return magic + Data(bytes: &count, count: 4) + salt + combined
    }

    static func decrypt(_ data: Data, password: String) throws -> Data {
        guard isEncrypted(data), data.count > magic.count + 20 + 28 else { throw BackupCryptoError.damaged }
        let bytes = [UInt8](data)
        let count = bytes[8 ..< 12].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard (10_000 ... 5_000_000).contains(count) else { throw BackupCryptoError.damaged }
        let box = try AES.GCM.SealedBox(combined: Data(bytes[28...]))
        do { return try AES.GCM.open(box, using: key(password, salt: Data(bytes[12 ..< 28]), rounds: count)) } catch { throw BackupCryptoError.wrongPassword }
    }

    private static func key(_ password: String, salt: Data, rounds: UInt32) throws -> SymmetricKey {
        let length = 32
        var derived = [UInt8](repeating: 0, count: length)
        let secret = Array(password.utf8).map { CChar(bitPattern: $0) }
        let status = salt.withUnsafeBytes { salt in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), secret, secret.count, salt.bindMemory(to: UInt8.self).baseAddress, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &derived, length)
        }
        guard status == kCCSuccess else { throw BackupCryptoError.damaged }
        return SymmetricKey(data: derived)
    }
}
