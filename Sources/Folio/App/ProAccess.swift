import Combine
import Foundation
import FolioCore

/// Whether the extra features are unlocked (#395). Every extra feature asks `ProAccess.shared.isUnlocked`.
/// The key is confirmed online at launch and every six hours; offline, the last confirmation counts until the key ends.
@MainActor
final class ProAccess: ObservableObject {
    static let shared = ProAccess()

    typealias Checker = @Sendable (String) async throws -> LicenseServer.Answer

    @Published private(set) var state: LicenseState = .none
    /// True while the server is asked.
    @Published private(set) var isChecking = false
    private let store: UnlockStore
    private let checker: Checker
    private let publicKey: Data
    private var timer: Timer?

    var isUnlocked: Bool { state.isUnlocked }

    /// Application Support/Folio, or the throwaway library's data folder for tests and self-tests.
    nonisolated static var keyFile: URL {
        let env = ProcessInfo.processInfo.environment
        if let path = env["FOLIO_UNLOCK_FILE"] { return URL(fileURLWithPath: path) }
        if let library = env["FOLIO_LIBRARY"] {
            return LibraryData.folder(URL(fileURLWithPath: library, isDirectory: true), "unlock").appendingPathComponent("Freischaltung.key")
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Folio/Freischaltung.key")
    }

    init(
        store: UnlockStore = UnlockStore(url: ProAccess.keyFile), checker: @escaping Checker = { try await LicenseServer().check($0) },
        publicKey: Data = UnlockKey.publicKey, startChecking: Bool = true
    ) {
        self.store = store
        self.publicKey = publicKey
        self.checker = checker
        evaluate()
        guard startChecking, store.load() != nil else { return }
        Task { await self.recheck() }
        timer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.recheck() }
        }
    }

    /// From what is stored, without the network (also when a key runs out while Folio is open).
    func evaluate(now: Date = Date()) {
        state = LicenseState.evaluate(key: store.load(), answer: store.loadAnswer(), now: now, publicKey: publicKey)
    }

    /// Asks the server about the stored key; offline nothing changes.
    func recheck(now: Date = Date()) async {
        guard let key = store.load() else { return evaluate(now: now) }
        isChecking = true
        defer { isChecking = false }
        if let answer = try? await checker(key) { try? store.saveAnswer(answer) }
        evaluate(now: now)
    }

    enum EntryResult: Equatable {
        case done(LicenseState)
        case offline
    }

    /// Checks a typed key with the server; only a confirmed key is saved, so a typo never replaces a working one.
    func enter(_ text: String, now: Date = Date()) async throws -> EntryResult {
        let local = LicenseState.evaluate(key: text, answer: nil, now: now, publicKey: publicKey)
        guard local == .unchecked else { return .done(local) }
        isChecking = true
        defer { isChecking = false }
        let answer: LicenseServer.Answer
        do {
            answer = try await checker(text)
        } catch {
            return .offline
        }
        let result = LicenseState.evaluate(key: text, answer: answer, now: now, publicKey: publicKey)
        if result.isUnlocked {
            try store.save(text)
            try store.saveAnswer(answer)
            state = result
        }
        return .done(result)
    }

    func remove() throws {
        try store.remove()
        state = .none
    }
}
