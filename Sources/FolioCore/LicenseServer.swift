import CryptoKit
import Foundation

/// The online side of the unlock key (#395): the Supabase project `folio-keys` knows which keys exist, until when
/// they count and whether they were revoked. Folio sends only a hash of the key, never the key itself.
/// The publishable key below is meant to be public; the tables are closed by row level security and the app may only
/// call `check_license`.
public struct LicenseServer: Sendable {
    public static let url = URL(string: "https://ukrmjvdcnhgqnkccjwzt.supabase.co/rest/v1/rpc/check_license")!
    public static let publishableKey = "sb_publishable_DWAC8LLpYx8ZvP2Ax02Fuw_vi9xnPny"
    /// Same formula in the key manager: SHA-256 over this prefix and the key without any whitespace, lowercase hex.
    static let hashPrefix = "FolioKey1:"

    public enum Status: String, Codable, Sendable { case valid, expired, revoked, unknown }

    public struct Answer: Equatable, Codable, Sendable {
        public var status: Status
        public var plan: String?
        /// nil: no end.
        public var expires: Date?
        public var checked: Date

        public init(status: Status, plan: String? = nil, expires: Date? = nil, checked: Date) {
            self.status = status
            self.plan = plan
            self.expires = expires
            self.checked = checked
        }
    }

    public enum CheckError: Error, Equatable { case offline, badAnswer }

    public static func hash(_ key: String) -> String {
        let cleaned = key.filter { !$0.isWhitespace }
        return SHA256.hash(data: Data((hashPrefix + cleaned).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    public init() {}

    public func check(_ key: String, now: Date = Date()) async throws -> Answer {
        var request = URLRequest(url: Self.url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue(Self.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["p_key_hash": Self.hash(key)])
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw CheckError.offline
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw CheckError.offline }
        return try Self.parse(data, now: now)
    }

    /// `{"status": …, "plan"?: …, "expires_at"?: …}`; an unknown status or a broken date is no answer.
    static func parse(_ data: Data, now: Date) throws -> Answer {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let raw = object["status"] as? String, let status = Status(rawValue: raw)
        else { throw CheckError.badAnswer }
        var expires: Date?
        if let text = object["expires_at"] as? String {
            guard let date = parseDate(text) else { throw CheckError.badAnswer }
            expires = date
        }
        return Answer(status: status, plan: object["plan"] as? String, expires: expires, checked: now)
    }

    static func parseDate(_ text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }
}

/// What the app shows and decides on: the stored key plus the last answer from the server.
public enum LicenseState: Equatable, Sendable {
    case none
    case unlocked(plan: String?, until: Date?, checked: Date)
    case expired(Date?)
    case revoked
    /// Signed correctly but not registered (or deleted) on the server.
    case unknown
    case invalid
    /// A key that was never confirmed online.
    case unchecked

    public var isUnlocked: Bool {
        if case .unlocked = self { return true }
        return false
    }

    /// Offline, the last confirmation counts until the key's end; the server's end wins over the date in the key.
    public static func evaluate(
        key: String?, answer: LicenseServer.Answer?, now: Date = Date(), publicKey: Data = UnlockKey.publicKey
    ) -> LicenseState {
        guard let key else { return .none }
        switch UnlockKey.check(key, now: now, publicKey: publicKey) {
        case .invalid: return .invalid
        case .revoked: return .revoked
        case .valid, .expired: break
        }
        guard let answer else { return .unchecked }
        switch answer.status {
        case .revoked: return .revoked
        case .unknown: return .unknown
        case .expired: return .expired(answer.expires)
        case .valid:
            if let end = answer.expires, now > end { return .expired(end) }
            return .unlocked(plan: answer.plan, until: answer.expires, checked: answer.checked)
        }
    }
}
