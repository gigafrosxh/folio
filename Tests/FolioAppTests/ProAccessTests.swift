import CryptoKit
import XCTest
import FolioCore
@testable import Folio

/// Unlocking with the license server (#395): only confirmed keys are saved, offline the last answer counts.
@MainActor
final class ProAccessTests: XCTestCase {
    private let signer = Curve25519.Signing.PrivateKey()
    private var dir: URL!
    private var store: UnlockStore { UnlockStore(url: dir.appendingPathComponent("Freischaltung.key")) }

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("proaccess-\(UUID().uuidString)")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: dir) }

    private func key() throws -> String {
        let today = UInt16(Date().timeIntervalSince(Date(timeIntervalSince1970: 1_767_225_600)) / 86_400)
        let end = today + 90
        let payload: [UInt8] = [1, 9, 9, 9, 9, 9, 9, 9, 9, UInt8(today >> 8), UInt8(today & 0xff), UInt8(end >> 8), UInt8(end & 0xff), 0xff, 1, 2]
        let signature = try signer.signature(for: Data("FolioUnlock1".utf8) + Data(payload))
        return try XCTUnwrap(Z85.encode(Data(payload) + signature))
    }

    private func access(_ checker: @escaping ProAccess.Checker) -> ProAccess {
        ProAccess(store: store, checker: checker, publicKey: signer.publicKey.rawRepresentation, startChecking: false)
    }

    private struct Offline: Error {}

    func testConfirmedKeyIsSavedAndSurvivesRestartOffline() async throws {
        let text = try key()
        let end = Date().addingTimeInterval(30 * 86_400)
        let online = access { _ in .init(status: .valid, plan: "pro", expires: end, checked: Date()) }
        let result = try await online.enter(text)
        XCTAssertTrue(online.isUnlocked, "\(result)")
        XCTAssertEqual(store.load(), text)
        // Next launch without internet: the last confirmation still counts.
        let offline = access { _ in throw Offline() }
        await offline.recheck()
        XCTAssertTrue(offline.isUnlocked)
        // After the end, offline locks.
        offline.evaluate(now: end.addingTimeInterval(60))
        XCTAssertFalse(offline.isUnlocked)
    }

    func testRevokedOnlineLocksAtOnce() async throws {
        let text = try key()
        let access = access { _ in .init(status: .valid, plan: "pro", expires: nil, checked: Date()) }
        _ = try await access.enter(text)
        XCTAssertTrue(access.isUnlocked)
        let later = self.access { _ in .init(status: .revoked, checked: Date()) }
        await later.recheck()
        XCTAssertEqual(later.state, .revoked)
    }

    func testRejectedOrOfflineEntryIsNotSaved() async throws {
        let text = try key()
        let unknown = try await access { _ in .init(status: .unknown, checked: Date()) }.enter(text)
        XCTAssertEqual(unknown, .done(.unknown))
        let offline = try await access { _ in throw Offline() }.enter(text)
        XCTAssertEqual(offline, .offline)
        let broken = try await access { _ in
            XCTFail("no request for a broken key")
            throw Offline()
        }.enter("kaputt")
        XCTAssertEqual(broken, .done(.invalid))
        XCTAssertNil(store.load())
    }

    func testRemoveForgetsKeyAndAnswer() async throws {
        let access = access { _ in .init(status: .valid, checked: Date()) }
        _ = try await access.enter(try key())
        try access.remove()
        XCTAssertEqual(access.state, .none)
        XCTAssertNil(store.load())
        XCTAssertNil(store.loadAnswer())
    }
}
