import XCTest
@testable import FolioCore

/// Language servers for project windows (#401).
final class ProjectLanguageServerTests: XCTestCase {
    typealias P = ProjectLanguageServer.Position

    func testPositionsAreUTF16() {
        let text = "a🎉b\nzweite\n" as NSString
        XCTAssertEqual(ProjectLanguageServer.position(of: 3, in: text), P(line: 0, character: 3))
        XCTAssertEqual(ProjectLanguageServer.position(of: 6, in: text), P(line: 1, character: 1))
        XCTAssertEqual(ProjectLanguageServer.offset(of: P(line: 1, character: 1), in: text), 6)
        XCTAssertEqual(ProjectLanguageServer.offset(of: P(line: 0, character: 99), in: text), 5, "clamped to the line")
        XCTAssertNil(ProjectLanguageServer.offset(of: P(line: 9, character: 0), in: text))
    }

    func testApplyEditsLastFirst() {
        let edits = [
            ProjectLanguageServer.TextEdit(start: P(line: 0, character: 4), end: P(line: 0, character: 7), newText: "sum"),
            ProjectLanguageServer.TextEdit(start: P(line: 1, character: 7), end: P(line: 1, character: 10), newText: "sum")
        ]
        XCTAssertEqual(ProjectLanguageServer.apply(edits, to: "int add(int a);\nreturn add(1);"), "int sum(int a);\nreturn sum(1);")
    }

    func testWorkspaceEditBothShapes() {
        let range: [String: Any] = ["start": ["line": 0, "character": 0], "end": ["line": 0, "character": 3]]
        let changes: [String: Any] = ["changes": ["file:///p/a.c": [["range": range, "newText": "x"]]]]
        XCTAssertEqual(ProjectLanguageServer.workspaceEdit(changes)[URL(fileURLWithPath: "/p/a.c")]?.count, 1)
        let documentChanges: [String: Any] = [
            "documentChanges": [["textDocument": ["uri": "file:///p/b.c", "version": 1], "edits": [["range": range, "newText": "y"]]]]
        ]
        XCTAssertEqual(ProjectLanguageServer.workspaceEdit(documentChanges)[URL(fileURLWithPath: "/p/b.c")]?.first?.newText, "y")
        XCTAssertTrue(ProjectLanguageServer.workspaceEdit(nil).isEmpty)
    }

    /// With the clangd from the Command Line Tools: diagnostics, definition and rename across a real project.
    func testClangdEndToEnd() async throws {
        try XCTSkipUnless(ProjectLanguageServer.isInstalled("c"), "clangd is not installed")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lsp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("main.c")
        let text = "int add(int a, int b) { return a + b; }\nint main(void) { return add(1, 2); }\nint broken(void) { return missing; }\n"
        try Data(text.utf8).write(to: file)
        let server = try XCTUnwrap(ProjectLanguageServer(language: "c", root: root))
        defer { server.shutdown() }
        let got = expectation(description: "diagnostics")
        let box = DiagnosticBox()
        server.onDiagnostics = { url, list in
            if url.lastPathComponent == "main.c", !list.isEmpty, box.set(list) { got.fulfill() }
        }
        server.open(file, text: text)
        await fulfillment(of: [got], timeout: 30)
        XCTAssertEqual(box.list.first?.line, 2)
        XCTAssertTrue(box.list.contains { $0.isError })

        let use = ProjectLanguageServer.position(of: (text as NSString).range(of: "add(1").location, in: text as NSString)
        let targets = await server.definition(file, at: use)
        XCTAssertEqual(targets.first?.position.line, 0)

        let edits = await server.rename(file, at: use, to: "sum")
        let changed = try XCTUnwrap(edits.values.first)
        XCTAssertTrue(ProjectLanguageServer.apply(changed, to: text).hasPrefix("int sum(int a, int b)"))
        XCTAssertTrue(ProjectLanguageServer.apply(changed, to: text).contains("return sum(1, 2)"))
    }
}

private final class DiagnosticBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [ProjectLanguageServer.Diagnostic]?
    var list: [ProjectLanguageServer.Diagnostic] { lock.withLock { stored ?? [] } }
    /// True only the first time, so the expectation is fulfilled once.
    func set(_ list: [ProjectLanguageServer.Diagnostic]) -> Bool {
        lock.withLock {
            guard stored == nil else { return false }
            stored = list
            return true
        }
    }
}
