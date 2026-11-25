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

    // MARK: License server (#395)

    func testHashFormulaMatchesKeyManager() {
        // The key manager computes SHA-256("FolioKey1:" + key without whitespace), lowercase hex.
        XCTAssertEqual(LicenseServer.hash("abc"), LicenseServer.hash(" a b\nc "))
        XCTAssertEqual(LicenseServer.hash("abc"), "4fab6b624e999d0c3f829e570e79529cda3093c03d264d8eb1990b99ee1a7fe4")
        XCTAssertTrue(LicenseServer.hash("abc").range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil)
    }

    func testServerAnswers() throws {
        let now = day(350)
        let valid = try LicenseServer.parse(
            Data(#"{"status":"valid","plan":"pro","expires_at":"2027-01-26T23:59:59.5+00:00","checked_at":"x"}"#.utf8), now: now)
        XCTAssertEqual(valid.status, .valid)
        XCTAssertEqual(valid.plan, "pro")
        XCTAssertEqual(valid.expires.map { Int($0.timeIntervalSince1970) }, 1_801_007_999)
        XCTAssertNil(try LicenseServer.parse(Data(#"{"status":"valid","plan":"lifetime","expires_at":null}"#.utf8), now: now).expires)
        XCTAssertEqual(try LicenseServer.parse(Data(#"{"status":"revoked"}"#.utf8), now: now).status, .revoked)
        XCTAssertThrowsError(try LicenseServer.parse(Data(#"{"status":"maybe"}"#.utf8), now: now))
        XCTAssertThrowsError(try LicenseServer.parse(Data(#"{"status":"valid","expires_at":"morgen"}"#.utf8), now: now))
        XCTAssertThrowsError(try LicenseServer.parse(Data("<html>".utf8), now: now))
    }

    func testStateFromKeyAndAnswer() throws {
        let key = try makeKey()
        let now = day(350)
        func state(_ answer: LicenseServer.Answer?, at date: Date = day(350)) -> LicenseState {
            LicenseState.evaluate(key: key, answer: answer, now: date, publicKey: pub)
        }
        XCTAssertEqual(LicenseState.evaluate(key: nil, answer: nil, publicKey: pub), .none)
        XCTAssertEqual(LicenseState.evaluate(key: "kaputt", answer: nil, publicKey: pub), .invalid)
        XCTAssertEqual(state(nil), .unchecked)
        let ok = LicenseServer.Answer(status: .valid, plan: "pro", expires: day(390.99), checked: now)
        XCTAssertEqual(state(ok), .unlocked(plan: "pro", until: day(390.99), checked: now))
        // Offline the last confirmation counts until the end the server gave, not longer.
        XCTAssertEqual(state(ok, at: day(391.5)), .expired(day(390.99)))
        // The server's end wins over the date in the key (lifetime licence).
        let lifetime = LicenseServer.Answer(status: .valid, plan: "lifetime", expires: nil, checked: now)
        XCTAssertTrue(state(lifetime, at: day(900)).isUnlocked)
        XCTAssertEqual(state(.init(status: .revoked, checked: now)), .revoked)
        XCTAssertEqual(state(.init(status: .unknown, checked: now)), .unknown)
        XCTAssertEqual(state(.init(status: .expired, expires: day(340), checked: now)), .expired(day(340)))
    }

    func testStoreKeepsAnswerAndRemovesBoth() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("unlock-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = UnlockStore(url: dir.appendingPathComponent("Freischaltung.key"))
        let answer = LicenseServer.Answer(status: .valid, plan: "pro", expires: day(390), checked: day(350))
        try store.save(try makeKey())
        try store.saveAnswer(answer)
        XCTAssertEqual(store.loadAnswer(), answer)
        try store.remove()
        XCTAssertNil(store.loadAnswer())
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Freischaltung.json").path))
    }
}
