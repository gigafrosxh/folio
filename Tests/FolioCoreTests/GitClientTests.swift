import XCTest
@testable import FolioCore

/// The IDE's Git side (#400), against a throwaway repository.
final class GitClientTests: XCTestCase {
    private var root: URL!
    private var git: GitClient!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("git-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        git = GitClient(root: root)
        try git.run(["init", "-q", "-b", "main"])
        try git.run(["config", "user.email", "test@example.invalid"])
        try git.run(["config", "user.name", "Test"])
        try git.run(["config", "commit.gpgsign", "false"])
        try write("a.txt", "eins\n")
        try git.stage(["a.txt"])
        try git.commit(message: "Start")
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    private func write(_ name: String, _ text: String) throws {
        let url = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func testStatusStageCommit() throws {
        XCTAssertTrue(git.isRepository)
        try write("a.txt", "eins\nzwei\n")
        try write("neu/b 🎉.txt", "b\n")
        var status = try git.status()
        XCTAssertEqual(status.branch, "main")
        XCTAssertEqual(status.changes.map(\.path), ["a.txt", "neu/b 🎉.txt"])
        XCTAssertEqual(status.changes[0].unstaged, .modified)
        XCTAssertEqual(status.changes[1].unstaged, .untracked)
        XCTAssertTrue(try git.diff("a.txt", staged: false).contains("+zwei"))
        XCTAssertTrue(try git.diff("neu/b 🎉.txt", staged: false).contains("+b"))

        try git.stage(["a.txt"])
        status = try git.status()
        XCTAssertEqual(status.changes[0].staged, .modified)
        XCTAssertNil(status.changes[0].unstaged)
        XCTAssertTrue(try git.diff("a.txt", staged: true).contains("+zwei"))
        try git.unstage(["a.txt"])
        XCTAssertNil(try git.status().changes[0].staged)

        try git.stage(["a.txt"])
        try git.commit(message: "Zwei \"Zeilen\"\n\nmit 'Text'")
        XCTAssertEqual(try git.run(["log", "-1", "--format=%B"]).stdout.trimmingCharacters(in: .whitespacesAndNewlines), "Zwei \"Zeilen\"\n\nmit 'Text'")
        XCTAssertEqual(try git.status().changes.map(\.path), ["neu/b 🎉.txt"])
    }

    func testBranches() throws {
        try git.switchBranch("feature/x", create: true)
        XCTAssertEqual(try git.status().branch, "feature/x")
        XCTAssertEqual(try git.branches().sorted(), ["feature/x", "main"])
        try git.switchBranch("main")
        XCTAssertThrowsError(try git.switchBranch("-x", create: true))
        XCTAssertThrowsError(try git.switchBranch("a..b", create: true))
    }

    func testRenameAndDeleteInStatus() throws {
        try git.run(["mv", "a.txt", "b.txt"])
        try write("c.txt", "c\n")
        try git.stage(["c.txt"])
        try git.commit(message: "c")
        try FileManager.default.removeItem(at: root.appendingPathComponent("c.txt"))
        let changes = try git.status().changes
        XCTAssertEqual(changes.first { $0.path == "c.txt" }?.unstaged, .deleted)
        XCTAssertFalse(changes.contains { $0.path == "a.txt" }, "the rename was committed")
    }

    func testFailureCarriesGitsMessage() {
        XCTAssertThrowsError(try git.switchBranch("gibtsnicht")) { error in
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
    }

    func testParsesAheadBehindAndRename() {
        let text =
            "# branch.oid abc\0# branch.head main\0# branch.upstream origin/main\0# branch.ab +2 -1\0"
            + "2 R. N... 100644 100644 100644 a b R100 neu.txt\0alt.txt\0" + "1 .M N... 100644 100644 100644 a b x y.txt\0"
        let status = GitClient.parseStatus(text)
        XCTAssertEqual(status.upstream, "origin/main")
        XCTAssertEqual(status.ahead, 2)
        XCTAssertEqual(status.behind, 1)
        XCTAssertEqual(status.changes.map(\.path), ["neu.txt", "x y.txt"])
        XCTAssertEqual(status.changes[0].staged, .renamed)
    }
}
