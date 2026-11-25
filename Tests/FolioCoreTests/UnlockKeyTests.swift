import CryptoKit
import XCTest
@testable import FolioCore

/// Unlock keys for the extra features (#395): signed, per person, with an expiry date.
final class UnlockKeyTests: XCTestCase {
    private let signer = Curve25519.Signing.PrivateKey()
    private var pub: Data { signer.publicKey.rawRepresentation }
    private let person: [UInt8] = [1, 2, 3, 4, 5, 6, 7, 0xab]

    /// What the key manager does: payload, signature, Z85.
    private func makeKey(issuedDay: UInt16 = 300, expiryDay: UInt16 = 390, version: UInt8 = 1, by key: Curve25519.Signing.PrivateKey? = nil) throws
        -> String
    {
        var payload: [UInt8] = [version] + person
        payload += [UInt8(issuedDay >> 8), UInt8(issuedDay & 0xff), UInt8(expiryDay >> 8), UInt8(expiryDay & 0xff), 0xff, 0x12, 0x34]
        let signature = try (key ?? signer).signature(for: UnlockKey.domain + Data(payload))
        return try XCTUnwrap(Z85.encode(Data(payload) + signature))
    }

    private func day(_ n: Double) -> Date { UnlockKey.epoch.addingTimeInterval(n * 86_400) }

    func testValidKeyIsHundredCharactersAndUnlocks() throws {
        let text = try makeKey()
        XCTAssertEqual(text.count, 100)
        guard case .valid(let key) = UnlockKey.check(text, now: day(350), publicKey: pub) else { return XCTFail("not valid") }
        XCTAssertEqual(key.person, "01020304050607ab")
        XCTAssertEqual(key.issued, day(300))
        XCTAssertEqual(key.features, 0xff)
    }

    func testExpiryCountsToTheEndOfTheDay() throws {
        let text = try makeKey(expiryDay: 390)
        if case .valid = UnlockKey.check(text, now: day(390.99), publicKey: pub) {} else { XCTFail("last day still counts") }
        if case .expired = UnlockKey.check(text, now: day(391.01), publicKey: pub) {} else { XCTFail("expired after the day") }
    }

    func testPastedWithSpacesAndLineBreaks() throws {
        let text = try makeKey()
        let pasted = "  " + text.prefix(50) + "\n" + text.dropFirst(50) + " \n"
        if case .valid = UnlockKey.check(pasted, now: day(350), publicKey: pub) {} else { XCTFail("whitespace is ignored") }
    }

    func testWrongKeysAreRejected() throws {
        let text = try makeKey()
        XCTAssertEqual(UnlockKey.check("", publicKey: pub), .invalid)
        XCTAssertEqual(UnlockKey.check(String(text.dropLast()), publicKey: pub), .invalid)
        XCTAssertEqual(UnlockKey.check(String(repeating: "a", count: 100), publicKey: pub), .invalid)
        // One changed character breaks the signature.
        var chars = Array(text)
        chars[20] = chars[20] == "a" ? "b" : "a"
        XCTAssertEqual(UnlockKey.check(String(chars), now: day(350), publicKey: pub), .invalid)
        // Signed by someone else, or another format version.
        XCTAssertEqual(UnlockKey.check(try makeKey(by: Curve25519.Signing.PrivateKey()), now: day(350), publicKey: pub), .invalid)
        XCTAssertEqual(UnlockKey.check(try makeKey(version: 2), now: day(350), publicKey: pub), .invalid)
        // Characters outside the alphabet (quotes, backslash) are no key.
        XCTAssertEqual(UnlockKey.check(String(text.dropLast()) + "\"", publicKey: pub), .invalid)
    }

    func testRevokedPerson() throws {
        XCTAssertEqual(UnlockKey.check(try makeKey(), now: day(350), publicKey: pub, revoked: ["01020304050607ab"]), .revoked)
    }

    func testRealPublicKeyRejectsTestKeys() throws {
        XCTAssertEqual(UnlockKey.check(try makeKey(), now: day(350)), .invalid)
    }

    func testZ85RoundTrip() {
        let data = Data((0..<80).map { UInt8($0 * 7 % 256) })
        XCTAssertEqual(Z85.decode(Z85.encode(data)!), data)
        XCTAssertEqual(Z85.encode(Data([0x86, 0x4F, 0xD2, 0x6F, 0xB5, 0x59, 0xF7, 0x5B])), "HelloWorld")
        XCTAssertNil(Z85.decode("#####"), "above 2^32")
    }

    func testStoreKeepsKeyPrivateAndRemovesIt() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("unlock-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = UnlockStore(url: dir.appendingPathComponent("Folio/Freischaltung.key"))
        XCTAssertNil(store.load())
        let text = try makeKey()
        try store.save(" " + text + "\n")
        XCTAssertEqual(store.load(), text)
        let mode = try FileManager.default.attributesOfItem(atPath: store.url.path)[.posixPermissions] as? Int
        XCTAssertEqual(mode, 0o600)
        try store.remove()
        XCTAssertNil(store.load())
        XCTAssertNoThrow(try store.remove(), "removing twice is fine")
    }
}
