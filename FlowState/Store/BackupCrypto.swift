import CommonCrypto
import CryptoKit
import Foundation

/// Passphrase encryption for backup files saved to Files.
///
/// Layout: `FSBK`, a format byte, PBKDF2 iterations (UInt32, big-endian), a 16-byte salt, then the
/// AES-256-GCM box (nonce, ciphertext, tag). The header is authenticated too, so a changed
/// iteration count or salt fails like a wrong passphrase. The key is PBKDF2-HMAC-SHA256 at
/// OWASP's recommended 600,000 iterations.
enum BackupCrypto {
    enum Failure: Error, Equatable {
        case passphraseTooShort
        case notABackup
        case unsupportedFormat(UInt8)
        case wrongPassphraseOrDamaged
        case keyDerivationFailed
    }

    static let magic = Data("FSBK".utf8)
    static let format: UInt8 = 1
    static let defaultIterations: UInt32 = 600_000
    static let minimumPassphraseLength = 8
    private static let saltLength = 16
    private static let headerLength = 4 + 1 + 4 + 16
    /// Refuses absurd counts in a damaged or hostile file instead of hanging on them.
    private static let iterationRange: ClosedRange<UInt32> = 1_000...10_000_000

    static func seal(_ plaintext: Data, passphrase: String, iterations: UInt32 = defaultIterations) throws -> Data {
        guard passphrase.count >= minimumPassphraseLength else { throw Failure.passphraseTooShort }
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        var header = magic
        header.append(format)
        header.append(contentsOf: withUnsafeBytes(of: iterations.bigEndian) { Array($0) })
        header.append(salt)
        let key = try deriveKey(passphrase, salt: salt, iterations: iterations)
        guard let box = try AES.GCM.seal(plaintext, using: key, authenticating: header).combined else {
            throw Failure.keyDerivationFailed
        }
        return header + box
    }

    static func open(_ file: Data, passphrase: String) throws -> Data {
        let bytes = [UInt8](file)
        guard bytes.count > headerLength, Data(bytes[0..<4]) == magic else { throw Failure.notABackup }
        guard bytes[4] == format else { throw Failure.unsupportedFormat(bytes[4]) }
        let iterations = bytes[5..<9].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard iterationRange.contains(iterations) else { throw Failure.wrongPassphraseOrDamaged }
        let header = Data(bytes[0..<headerLength])
        let salt = Data(bytes[9..<headerLength])
        let key = try deriveKey(passphrase, salt: salt, iterations: iterations)
        do {
            let box = try AES.GCM.SealedBox(combined: Data(bytes[headerLength...]))
            return try AES.GCM.open(box, using: key, authenticating: header)
        } catch {
            throw Failure.wrongPassphraseOrDamaged
        }
    }

    private static func deriveKey(_ passphrase: String, salt: Data, iterations: UInt32) throws -> SymmetricKey {
        // The same passphrase typed on another keyboard can differ in Unicode form; normalize it.
        let password = passphrase.precomposedStringWithCanonicalMapping
        let length = 32
        var derived = [UInt8](repeating: 0, count: length)
        let status = salt.withUnsafeBytes { saltBytes in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                password, password.utf8.count,
                saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations,
                &derived, length
            )
        }
        guard status == kCCSuccess else { throw Failure.keyDerivationFailed }
        return SymmetricKey(data: derived)
    }
}
