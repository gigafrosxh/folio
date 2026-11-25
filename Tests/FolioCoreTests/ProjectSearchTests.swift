import XCTest
@testable import FolioCore

/// Search and replace across a project (#398).
final class ProjectSearchTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("search-\(UUID().uuidString)")
        let fm = FileManager.default
        for dir in ["src", "node_modules/pkg", ".git"] { try fm.createDirectory(at: root.appendingPathComponent(dir), withIntermediateDirectories: true) }
        try Data("let total = 1\nlet subtotal = total + 2\n// Total\n".utf8).write(to: root.appendingPathComponent("src/a.swift"))
        try Data("total = 3\nprint(total)\n".utf8).write(to: root.appendingPathComponent("src/b.py"))
        try Data("total\n".utf8).write(to: root.appendingPathComponent("node_modules/pkg/x.js"))
        try Data("total\n".utf8).write(to: root.appendingPathComponent(".git/config"))
        try Data([0x74, 0x6f, 0x74, 0, 0x61, 0x6c]).write(to: root.appendingPathComponent("src/bin.dat"))
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    private func run(_ s: ProjectSearch) throws -> ProjectSearch.Result { try s.run(in: root) }

    func testPlainSearchSkipsToolFoldersAndBinaries() throws {
        let r = try run(ProjectSearch(query: "total"))
        XCTAssertEqual(r.files.map(\.lastPathComponent), ["a.swift", "b.py"])
        XCTAssertEqual(r.matches.count, 6, "case-insensitive: total ×3 in a.swift incl. subtotal and Total, ×2 in b.py… ")
        let first = try XCTUnwrap(r.matches.first)
        XCTAssertEqual(first.line, 1)
        XCTAssertEqual((first.lineText as NSString).substring(with: first.lineRange), "total")
        XCTAssertEqual(r.matches.map(\.line), [1, 2, 2, 3, 1, 2])
    }

    func testOptions() throws {
        XCTAssertEqual(try run(ProjectSearch(query: "total", caseSensitive: true)).matches.count, 5)
        XCTAssertEqual(try run(ProjectSearch(query: "total", wholeWord: true)).matches.count, 5)
        XCTAssertEqual(try run(ProjectSearch(query: "total", caseSensitive: true, wholeWord: true)).matches.count, 4)
        XCTAssertEqual(try run(ProjectSearch(query: "t[a-z]+l =", regex: true)).matches.count, 3)
        XCTAssertEqual(try run(ProjectSearch(query: "total", include: "*.py")).files.map(\.lastPathComponent), ["b.py"])
        XCTAssertEqual(try run(ProjectSearch(query: "a.swift")).matches.count, 0, "dots are literal without regex")
        XCTAssertThrowsError(try ProjectSearch(query: "(", regex: true).expression())
        XCTAssertTrue(try run(ProjectSearch(query: "")).matches.isEmpty)
    }

    func testReplace() throws {
        let s = ProjectSearch(query: "total", caseSensitive: true, wholeWord: true)
        let (text, count) = try s.replacing(in: "let total = subtotal + total", with: "sum")
        XCTAssertEqual(text, "let sum = subtotal + sum")
        XCTAssertEqual(count, 2)
        // Without regex, $ and \\ in the replacement are literal.
        XCTAssertEqual(try ProjectSearch(query: "a").replacing(in: "a", with: "$1\\").text, "$1\\")
        // With regex, groups work.
        XCTAssertEqual(try ProjectSearch(query: "(\\w+) = (\\d)", regex: true).replacing(in: "x = 1", with: "$2 = $1").text, "1 = x")
    }

    func testRangesAreUTF16ForEmojiLines() throws {
        try Data("🎉 total\n".utf8).write(to: root.appendingPathComponent("src/e.md"))
        let m = try XCTUnwrap(try run(ProjectSearch(query: "total", include: "*.md")).matches.first)
        XCTAssertEqual(m.range, NSRange(location: 3, length: 5))
        XCTAssertEqual((m.lineText as NSString).substring(with: m.lineRange), "total")
    }

    func testGlob() {
        XCTAssertTrue(ProjectSearch.glob("*.swift", matches: "Main.SWIFT"))
        XCTAssertTrue(ProjectSearch.glob("Package.*", matches: "Package.swift"))
        XCTAssertFalse(ProjectSearch.glob("*.py", matches: "a.pyc"))
        XCTAssertTrue(ProjectSearch.glob("?.py", matches: "a.py"))
    }
}
