import CryptoKit
import Foundation

/// The key that unlocks Folio's extra features (#395).
///
/// A key is 100 characters of Z85 text (digits, letters and 23 symbols) encoding 80 bytes: 16 bytes of payload
/// (version, person, issue and expiry day, features, random nonce) and an Ed25519 signature over them. Keys are made
/// with the owner's private key in the local key manager, which never enters this repository; Folio only holds the
/// public key, so it can check every key offline and a new key needs no new release. A person is locked out by
/// letting their key expire or by listing their id in `revokedPeople`.
///
/// The source is public: a key keeps official builds closed to casual use, not to someone who rebuilds Folio.
public struct UnlockKey: Equatable, Sendable {
    public static let length = 100
    static let version: UInt8 = 1
    static let domain = Data("FolioUnlock1".utf8)
    /// Public half of the signing key; the private half lives only in the owner's key manager.
    public static let publicKey = Data(base64Encoded: "hrjjlA+NL/1NGAbmXq5rgaAT9GUOjy6iKiBI+OMy3+o=")!
    /// People whose keys no longer count, as 16 hex digits (shown in the key manager).
    public static let revokedPeople: Set<String> = []
    /// Day 0 of the issue and expiry dates.
    static let epoch = Date(timeIntervalSince1970: 1_767_225_600)  // 2026-01-01 00:00 UTC

    public var person: String
    public var issued: Date
    /// The key counts up to the end of this day (UTC).
    public var expires: Date
    public var features: UInt8

    public enum Status: Equatable, Sendable {
        case valid(UnlockKey)
        case expired(UnlockKey)
        case revoked
        case invalid
    }

    /// Checks a key as typed or pasted; spaces and line breaks around and inside it are ignored.
    public static func check(_ text: String, now: Date = Date(), publicKey: Data = publicKey, revoked: Set<String> = revokedPeople)
        -> Status
    {
        let cleaned = text.filter { !$0.isWhitespace }
        guard cleaned.count == length, let bytes = Z85.decode(cleaned), bytes.count == 80, bytes[0] == version,
            let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey),
            key.isValidSignature(bytes[16..<80], for: domain + bytes[0..<16])
        else { return .invalid }
        let p = [UInt8](bytes)
        let day = { (i: Int) in TimeInterval(UInt16(p[i]) << 8 | UInt16(p[i + 1])) * 86_400 }
        let unlock = UnlockKey(
            person: p[1..<9].map { String(format: "%02x", $0) }.joined(),
            issued: epoch.addingTimeInterval(day(9)),
            expires: epoch.addingTimeInterval(day(11) + 86_399),
            features: p[13])
        if revoked.contains(unlock.person) { return .revoked }
        return now <= unlock.expires ? .valid(unlock) : .expired(unlock)
    }
}

/// ZeroMQ's Z85 encoding: 4 bytes ↔ 5 printable characters, no quotes, backslash or space.
public enum Z85 {
    static let alphabet = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.-:+=^!/*?&<>()[]{}@%$#")
    static let values: [Character: UInt32] = Dictionary(uniqueKeysWithValues: alphabet.enumerated().map { ($1, UInt32($0)) })

    public static func encode(_ data: Data) -> String? {
        guard data.count % 4 == 0 else { return nil }
        let bytes = [UInt8](data)
        var out = ""
        for i in stride(from: 0, to: bytes.count, by: 4) {
            var value = bytes[i..<i + 4].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
            var chunk = [Character](repeating: "0", count: 5)
            for j in (0..<5).reversed() {
                chunk[j] = alphabet[Int(value % 85)]
                value /= 85
            }
            out.append(contentsOf: chunk)
        }
        return out
    }

    public static func decode(_ text: String) -> Data? {
        let chars = Array(text)
        guard chars.count % 5 == 0 else { return nil }
        var out = Data(capacity: chars.count / 5 * 4)
        for i in stride(from: 0, to: chars.count, by: 5) {
            var value: UInt64 = 0
            for c in chars[i..<i + 5] {
                guard let v = values[c] else { return nil }
                value = value * 85 + UInt64(v)
            }
            guard value <= UInt64(UInt32.max) else { return nil }
            withUnsafeBytes(of: UInt32(value).bigEndian) { out.append(contentsOf: $0) }
        }
        return out
    }
}

/// Where the entered key is kept: one file, readable only by the user, outside the library so backups and synced
/// libraries never carry it. It survives updates because the app bundle is never touched (#395).
public struct UnlockStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public func load() -> String? {
        (try? String(contentsOf: url, encoding: .utf8)).map { $0.filter { !$0.isWhitespace } }.flatMap { $0.isEmpty ? nil : $0 }
    }

    public func save(_ key: String) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(key.filter { !$0.isWhitespace }.utf8).write(to: url, options: [.atomic])
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    /// The last answer of the license server, next to the key.
    var answerURL: URL { url.deletingPathExtension().appendingPathExtension("json") }

    public func loadAnswer() -> LicenseServer.Answer? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? Data(contentsOf: answerURL)).flatMap { try? decoder.decode(LicenseServer.Answer.self, from: $0) }
    }

    public func saveAnswer(_ answer: LicenseServer.Answer) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: answerURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(answer).write(to: answerURL, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: answerURL.path)
    }

    public func remove() throws {
        for file in [url, answerURL] where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }
}
