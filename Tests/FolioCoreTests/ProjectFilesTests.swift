import XCTest
@testable import FolioCore

/// Files for the IDE's project window (#397).
final class ProjectFilesTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("project-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Sources/App"), withIntermediateDirectories: true)
        for name in [".git", "node_modules", ".build"] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(name), withIntermediateDirectories: true)
        }
        for name in ["b.swift", "A.md", "a10.txt", "a2.txt", ".hidden", ".gitignore", "Sources/App/main.swift"] {
            try Data("x".utf8).write(to: root.appendingPathComponent(name))
        }
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func testTreeShowsFoldersFirstAndHidesToolFolders() {
        XCTAssertEqual(ProjectFiles.children(of: root).map(\.name), ["Sources", ".gitignore", "A.md", "a2.txt", "a10.txt", "b.swift"])
        XCTAssertTrue(ProjectFiles.children(of: root)[0].isFolder)
    }

    func testLinkedFolderIsNotFollowed() throws {
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("raus"), withDestinationURL: URL(fileURLWithPath: "/"))
        XCTAssertEqual(ProjectFiles.children(of: root).first { $0.name == "raus" }?.isFolder, false)
        XCTAssertFalse(ProjectFiles.isInside(root.appendingPathComponent("raus/etc"), root: root))
        XCTAssertTrue(ProjectFiles.isInside(root.appendingPathComponent("Sources/neu.swift"), root: root))
        XCTAssertFalse(ProjectFiles.isInside(root.appendingPathComponent("../anderes"), root: root))
    }

    func testReadTextEncodingsAndBinary() throws {
        let utf8 = root.appendingPathComponent("u.txt")
        try Data("Grüße 🎉".utf8).write(to: utf8)
        XCTAssertEqual(try ProjectFiles.read(utf8).text, "Grüße 🎉")
        let latin = root.appendingPathComponent("l.txt")
        try Data([0x47, 0x72, 0xFC, 0xDF, 0x65]).write(to: latin)
        let old = try ProjectFiles.read(latin)
        XCTAssertEqual(old.text, "Grüße")
        XCTAssertEqual(old.encoding, .isoLatin1)
        // A character Latin-1 cannot hold turns the file into UTF-8 instead of failing.
        XCTAssertEqual(try ProjectFiles.write("Grüße 🎉", to: latin, encoding: .isoLatin1), .utf8)
        XCTAssertEqual(try ProjectFiles.read(latin).text, "Grüße 🎉")
        let binary = root.appendingPathComponent("b.bin")
        try Data([0x89, 0x50, 0x4E, 0x47, 0, 1, 2]).write(to: binary)
        XCTAssertThrowsError(try ProjectFiles.read(binary)) { XCTAssertEqual($0 as? ProjectFiles.OpenError, .binary) }
    }

    func testLargeFileOpensReadOnly() throws {
        let big = root.appendingPathComponent("big.log")
        try Data(repeating: 0x61, count: ProjectFiles.editableBytes + 1).write(to: big)
        XCTAssertTrue(try ProjectFiles.read(big).readOnly)
        XCTAssertFalse(try ProjectFiles.read(root.appendingPathComponent("b.swift")).readOnly)
    }

    func testLanguages() {
        func lang(_ name: String) -> String { ProjectFiles.language(for: URL(fileURLWithPath: "/p/" + name)) }
        XCTAssertEqual(lang("main.swift"), "swift")
        XCTAssertEqual(lang("app.py"), "python")
        XCTAssertEqual(lang("x.tsx"), "typescript")
        XCTAssertEqual(lang("Makefile"), "bash")
        XCTAssertEqual(lang("README"), "plain")
    }

    func testFreeNames() throws {
        XCTAssertEqual(ProjectFiles.freeURL(in: root, name: "neu.txt").lastPathComponent, "neu.txt")
        XCTAssertEqual(ProjectFiles.freeURL(in: root, name: "a2.txt").lastPathComponent, "a2 2.txt")
        XCTAssertEqual(ProjectFiles.freeURL(in: root, name: "Sources").lastPathComponent, "Sources 2")
    }

    func testRelativePath() {
        let file = root.appendingPathComponent("Sources/App/main.swift")
        XCTAssertEqual(ProjectFiles.relativePath(file, root: root), "Sources/App/main.swift")
        XCTAssertEqual(ProjectFiles.relativePath(file, root: root.resolvingSymlinksInPath()), "Sources/App/main.swift")
    }
}
