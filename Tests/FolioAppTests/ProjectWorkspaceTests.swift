import XCTest
import FolioCore
@testable import Folio

/// The project window's state (#397): tabs, saving, outside changes, tree actions inside the project only.
@MainActor
final class ProjectWorkspaceTests: XCTestCase {
    private var root: URL!
    private var workspace: ProjectWorkspace!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("ws-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("src"), withIntermediateDirectories: true)
        try Data("print(1)\n".utf8).write(to: root.appendingPathComponent("src/main.py"))
        workspace = ProjectWorkspace(root: root)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
        var recent = UserDefaults.standard.stringArray(forKey: ProjectWorkspace.recentKey) ?? []
        recent.removeAll { $0.contains("/ws-") }
        UserDefaults.standard.set(recent, forKey: ProjectWorkspace.recentKey)
    }

    private var file: URL { root.appendingPathComponent("src/main.py") }

    func testOpenEditSaveAndClose() throws {
        workspace.open(file)
        workspace.open(file)
        XCTAssertEqual(workspace.tabs.count, 1, "opening twice selects the tab")
        let tab = try XCTUnwrap(workspace.current)
        XCTAssertEqual(tab.block.language, "python")
        tab.block.storage.append(NSAttributedString(string: "print(2)\n"))
        tab.markChanged()
        workspace.close(tab)
        XCTAssertTrue(workspace.closing === tab, "unsaved changes ask first")
        XCTAssertEqual(workspace.tabs.count, 1)
        workspace.save()
        XCTAssertFalse(tab.isDirty)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "print(1)\nprint(2)\n")
        workspace.close(tab)
        XCTAssertTrue(workspace.tabs.isEmpty)
    }

    func testOutsideChangeReloadsCleanTabAndKeepsDirtyOne() async throws {
        workspace.open(file)
        let tab = try XCTUnwrap(workspace.current)
        try await Task.sleep(for: .milliseconds(1100))
        try Data("neu\n".utf8).write(to: file)
        workspace.checkOutsideChanges()
        XCTAssertEqual(tab.text, "neu\n")
        tab.block.storage.append(NSAttributedString(string: "meins"))
        tab.markChanged()
        try await Task.sleep(for: .milliseconds(1100))
        try Data("fremd\n".utf8).write(to: file)
        workspace.checkOutsideChanges()
        XCTAssertEqual(tab.text, "neu\nmeins")
        XCTAssertNotNil(workspace.message)
    }

    func testRenameFolderMovesOpenTabs() throws {
        workspace.open(file)
        let renamed = try XCTUnwrap(workspace.rename(root.appendingPathComponent("src"), to: "lib"))
        XCTAssertEqual(workspace.current?.url, renamed.appendingPathComponent("main.py"))
        XCTAssertEqual(workspace.selectedTab, renamed.appendingPathComponent("main.py"))
        XCTAssertNil(workspace.rename(renamed, to: "../raus"), "no slashes")
        XCTAssertNil(workspace.rename(renamed, to: ".."))
    }

    func testNewFileFolderAndTrash() throws {
        let folder = try XCTUnwrap(workspace.newFolder(in: root))
        XCTAssertEqual(folder.lastPathComponent, "Neuer Ordner")
        let new = try XCTUnwrap(workspace.newFile(in: folder))
        XCTAssertEqual(workspace.current?.url, new)
        workspace.trash(folder)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertTrue(workspace.tabs.isEmpty, "tabs inside the trashed folder close")
        workspace.trash(root)
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.path), "the project itself is never trashed")
    }

    func testUnsavedFileBlocksTrash() throws {
        workspace.open(file)
        workspace.current?.markChanged()
        workspace.trash(root.appendingPathComponent("src"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        XCTAssertNotNil(workspace.message)
    }

    func testBinaryFileReportsInsteadOfOpening() throws {
        let png = root.appendingPathComponent("bild.png")
        try Data([0x89, 0x50, 0, 0]).write(to: png)
        workspace.open(png)
        XCTAssertTrue(workspace.tabs.isEmpty)
        XCTAssertEqual(workspace.message, "„bild.png“: Das ist keine Textdatei.")
    }
}

/// Search and replace in the project window (#398): open tabs count with their unsaved text.
@MainActor
final class ProjectSearchModelTests: XCTestCase {
    private var root: URL!
    private var workspace: ProjectWorkspace!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("ws-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("alt alt\n".utf8).write(to: root.appendingPathComponent("a.txt"))
        try Data("alt\n".utf8).write(to: root.appendingPathComponent("b.txt"))
        workspace = ProjectWorkspace(root: root)
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    private func waitForSearch() async throws {
        for _ in 0..<100 where workspace.search.isSearching { try await Task.sleep(for: .milliseconds(20)) }
    }

    func testSearchSeesUnsavedTabAndReplaceKeepsItOpen() async throws {
        workspace.open(root.appendingPathComponent("a.txt"))
        let tab = try XCTUnwrap(workspace.current)
        tab.replaceAll(with: "alt alt alt\n")
        let search = workspace.search
        search.query = "alt"
        search.run()
        try await waitForSearch()
        XCTAssertEqual(search.result.matches.count, 4, "3 in the unsaved tab, 1 in b.txt")
        search.replacement = "neu"
        XCTAssertEqual(search.replace(), 4)
        XCTAssertEqual(tab.text, "neu neu neu\n")
        XCTAssertTrue(tab.isDirty, "open tabs are saved with ⌘S")
        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("a.txt"), encoding: .utf8), "alt alt\n")
        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("b.txt"), encoding: .utf8), "neu\n")
        try await waitForSearch()
        XCTAssertTrue(search.result.matches.isEmpty)
    }

    func testBadPatternShowsErrorInsteadOfSearching() {
        let search = workspace.search
        search.regex = true
        search.query = "(["
        search.run()
        XCTAssertNotNil(search.error)
        XCTAssertFalse(search.isSearching)
    }
}

/// Running a configuration in the project window (#399).
@MainActor
final class ProjectRunModelTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("runs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("x = 1\n".utf8).write(to: root.appendingPathComponent("main.py"))
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    private func wait(_ model: ProjectRunModel) async throws {
        // Generous: under load a login shell can take seconds to start.
        for _ in 0..<1000 where model.running != nil || model.exitStatus == nil { try await Task.sleep(for: .milliseconds(20)) }
    }

    func testRunShowsOutputStatusAndProblems() async throws {
        let model = ProjectRunModel(root: root)
        model.run(.init(name: "t", command: "echo \"$GREETING\"; echo 'main.py:1:1: error: kaputt'; exit 3", environment: ["GREETING": "hallo"]))
        try await wait(model)
        XCTAssertTrue(model.output.contains("hallo"), model.output)
        XCTAssertEqual(model.exitStatus, 3)
        for _ in 0..<100 where model.problems.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.problems.map(\.line), [1])
    }

    func testStopEndsALongRun() async throws {
        let model = ProjectRunModel(root: root)
        model.run(.init(name: "lang", command: "sleep 30"))
        XCTAssertNotNil(model.running)
        model.stop()
        XCTAssertNil(model.running)
        XCTAssertTrue(model.output.contains("[Gestoppt]"))
    }

    func testSuggestionsUntilSaved() throws {
        let model = ProjectRunModel(root: root)
        XCTAssertEqual(model.available.map(\.command), ["python3 main.py"])
        try model.save([.init(name: "Eigen", command: "make")])
        XCTAssertEqual(model.available.map(\.name), ["Eigen"])
        XCTAssertEqual(model.selected?.name, "Eigen")
    }
}

/// Git in the project window (#400).
@MainActor
final class ProjectGitModelTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("gitws-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let git = GitClient(root: root)
        try git.run(["init", "-q", "-b", "main"])
        try git.run(["config", "user.email", "test@example.invalid"])
        try git.run(["config", "user.name", "Test"])
        try git.run(["config", "commit.gpgsign", "false"])
        try Data("a\n".utf8).write(to: root.appendingPathComponent("a.txt"))
        try git.stage(["a.txt"])
        try git.commit(message: "Start")
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    private func settle(_ model: ProjectGitModel, until done: () -> Bool) async throws {
        for _ in 0..<250 where !done() { try await Task.sleep(for: .milliseconds(20)) }
    }

    func testStageCommitAndBadges() async throws {
        let model = ProjectGitModel(root: root)
        try Data("a\nb\n".utf8).write(to: root.appendingPathComponent("a.txt"))
        model.refresh()
        try await settle(model) { model.isRepository && !model.unstaged.isEmpty }
        XCTAssertEqual(model.status.branch, "main")
        XCTAssertEqual(model.badge(for: root.appendingPathComponent("a.txt")), .modified)
        model.stage(model.unstaged[0])
        try await settle(model) { model.busy == nil && !model.staged.isEmpty }
        model.message = "Zweite Zeile"
        model.commit()
        try await settle(model) { model.busy == nil && model.status.changes.isEmpty }
        XCTAssertTrue(model.status.changes.isEmpty)
        XCTAssertNil(model.error)
        XCTAssertEqual(model.message, "")
    }

    func testErrorsAreShown() async throws {
        let model = ProjectGitModel(root: root)
        model.switchTo("gibtsnicht")
        try await settle(model) { model.busy == nil && model.error != nil }
        XCTAssertNotNil(model.error)
    }

    func testFolderWithoutGit() async throws {
        let plain = FileManager.default.temporaryDirectory.appendingPathComponent("nogit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: plain, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: plain) }
        let model = ProjectGitModel(root: plain)
        model.refresh()
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertFalse(model.isRepository)
        XCTAssertNil(model.badge(for: plain.appendingPathComponent("x")))
    }
}

/// Language servers in the project window (#401), with the clangd of the Command Line Tools.
@MainActor
final class ProjectLanguageServiceTests: XCTestCase {
    private var root: URL!
    private var workspace: ProjectWorkspace!

    override func setUp() async throws {
        try XCTSkipUnless(ProjectLanguageServer.isInstalled("c"), "clangd is not installed")
        root = FileManager.default.temporaryDirectory.appendingPathComponent("lspws-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("int add(int a, int b);\nint broken(void) { return missing; }\n".utf8).write(to: root.appendingPathComponent("lib.h"))
        try Data("#include \"lib.h\"\nint main(void) { return add(1, 2); }\n".utf8).write(to: root.appendingPathComponent("main.c"))
        workspace = ProjectWorkspace(root: root)
    }

    override func tearDown() async throws {
        workspace?.languages.shutdown()
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    func testDiagnosticsReachTheTabAndProblems() async throws {
        workspace.open(root.appendingPathComponent("lib.h"))
        let tab = try XCTUnwrap(workspace.current)
        for _ in 0..<500 where tab.block.diagnostics.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(tab.block.diagnostics.first?.line, 2)
        XCTAssertEqual(workspace.languages.problems.first?.file.lastPathComponent, "lib.h")
        // Fixing the code clears the marks.
        tab.replaceAll(with: "int add(int a, int b);\n")
        workspace.languages.changed(tab)
        for _ in 0..<500 where !tab.block.diagnostics.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(tab.block.diagnostics.isEmpty)
    }

    func testMissingServerIsReportedOnce() throws {
        try Data("x = 1\n".utf8).write(to: root.appendingPathComponent("a.kt"))
        try XCTSkipIf(ProjectLanguageServer.isInstalled("kotlin"), "a Kotlin server is installed")
        workspace.open(root.appendingPathComponent("a.kt"))
        XCTAssertTrue(workspace.message?.contains("kein Language Server") == true, workspace.message ?? "")
    }
}
