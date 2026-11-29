import XCTest
@testable import FlowState

final class BackupCryptoTests: XCTestCase {
    /// Well below the shipping count, to keep tests fast; the format stores the count it used.
    private let iterations: UInt32 = 1_000
    private let passphrase = "correct horse battery"
    private let plaintext = Data("{\"hello\":\"world\"}".utf8)

    private func sealed() throws -> Data {
        try BackupCrypto.seal(plaintext, passphrase: passphrase, iterations: iterations)
    }

    private func assertFails(_ file: Data, passphrase: String? = nil, with failure: BackupCrypto.Failure,
                             file source: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try BackupCrypto.open(file, passphrase: passphrase ?? self.passphrase), file: source, line: line) {
            XCTAssertEqual($0 as? BackupCrypto.Failure, failure, file: source, line: line)
        }
    }

    func testRoundTrip() throws {
        XCTAssertEqual(try BackupCrypto.open(sealed(), passphrase: passphrase), plaintext)
    }

    func testEachSealUsesFreshSaltAndNonce() throws {
        XCTAssertNotEqual(try sealed(), try sealed())
    }

    func testHeaderLayout() throws {
        let file = try sealed()
        XCTAssertEqual(file.prefix(4), BackupCrypto.magic)
        XCTAssertEqual(file[4], BackupCrypto.format)
        XCTAssertEqual(Array(file[5..<9]), [0x00, 0x00, 0x03, 0xE8])
    }

    func testWrongPassphraseFails() throws {
        assertFails(try sealed(), passphrase: "wrong horse battery", with: .wrongPassphraseOrDamaged)
    }

    func testChangedCiphertextFails() throws {
        var file = try sealed()
        file[file.count - 20] ^= 0x01
        assertFails(file, with: .wrongPassphraseOrDamaged)
    }

    func testChangedHeaderFails() throws {
        var file = try sealed()
        file[8] ^= 0x01
        assertFails(file, with: .wrongPassphraseOrDamaged)
        var salted = try sealed()
        salted[12] ^= 0x01
        assertFails(salted, with: .wrongPassphraseOrDamaged)
    }

    func testAbsurdIterationCountIsRefused() throws {
        var file = try sealed()
        file[5] = 0xFF
        assertFails(file, with: .wrongPassphraseOrDamaged)
    }

    func testOtherFilesAreNotBackups() throws {
        assertFails(Data("FSB".utf8), with: .notABackup)
        var file = try sealed()
        file[0] = UInt8(ascii: "X")
        assertFails(file, with: .notABackup)
    }

    func testUnknownFormatIsReported() throws {
        var file = try sealed()
        file[4] = 9
        assertFails(file, with: .unsupportedFormat(9))
    }

    func testShortPassphraseIsRefused() {
        XCTAssertThrowsError(try BackupCrypto.seal(plaintext, passphrase: "short", iterations: iterations)) {
            XCTAssertEqual($0 as? BackupCrypto.Failure, .passphraseTooShort)
        }
    }

    func testUnicodeFormsOfThePassphraseMatch() throws {
        let composed = "caf\u{E9} au lait"
        let decomposed = "cafe\u{301} au lait"
        let file = try BackupCrypto.seal(plaintext, passphrase: composed, iterations: iterations)
        XCTAssertEqual(try BackupCrypto.open(file, passphrase: decomposed), plaintext)
    }
}
