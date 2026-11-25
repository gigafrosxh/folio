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
