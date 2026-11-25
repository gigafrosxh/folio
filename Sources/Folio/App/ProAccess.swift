import Combine
import Foundation
import FolioCore

/// Whether the extra features are unlocked (#395). Every extra feature asks `ProAccess.shared.isUnlocked`.
/// The status is checked again on each launch and every hour, so a key also runs out while Folio stays open.
@MainActor
final class ProAccess: ObservableObject {
    static let shared = ProAccess()

    @Published private(set) var status: UnlockKey.Status?
    private let store: UnlockStore
    private var timer: Timer?

    var isUnlocked: Bool {
        if case .valid = status { return true }
        return false
    }

    /// Application Support/Folio, or the throwaway library's data folder for tests and self-tests.
    static var keyFile: URL {
        let env = ProcessInfo.processInfo.environment
        if let path = env["FOLIO_UNLOCK_FILE"] { return URL(fileURLWithPath: path) }
        if let library = env["FOLIO_LIBRARY"] {
            return LibraryData.folder(URL(fileURLWithPath: library, isDirectory: true), "unlock").appendingPathComponent("Freischaltung.key")
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Folio/Freischaltung.key")
    }

    init(store: UnlockStore = UnlockStore(url: ProAccess.keyFile)) {
        self.store = store
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh(now: Date = Date()) {
        status = store.load().map { UnlockKey.check($0, now: now) }
    }

    /// Checks a typed key; only a valid one is saved, so a typo never replaces a working key.
    @discardableResult
    func enter(_ text: String, now: Date = Date()) throws -> UnlockKey.Status {
        let result = UnlockKey.check(text, now: now)
        if case .valid = result {
            try store.save(text)
            status = result
        }
        return result
    }

    func remove() throws {
        try store.remove()
        status = nil
    }
}
