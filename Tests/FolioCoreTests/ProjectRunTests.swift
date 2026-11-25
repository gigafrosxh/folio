import XCTest
@testable import FolioCore

/// Run configurations and build-output locations (#399).
final class ProjectRunTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Sources/App"), withIntermediateDirectories: true)
        try Data("x\n".utf8).write(to: root.appendingPathComponent("Sources/App/main.swift"))
        try Data("x\n".utf8).write(to: root.appendingPathComponent("app.py"))
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func testConfigRoundTripAndDirectory() throws {
        XCTAssertEqual(ProjectConfig.load(from: root), ProjectConfig())
        let config = ProjectConfig(runConfigurations: [.init(name: "Test", command: "swift test", directory: "Sources", environment: ["A": "1"])])
        try config.save(to: root)
        XCTAssertEqual(ProjectConfig.load(from: root), config)
        XCTAssertEqual(config.runConfigurations[0].workingDirectory(in: root).lastPathComponent, "Sources")
        XCTAssertEqual(RunConfiguration(name: "x", command: "x", directory: "../..").workingDirectory(in: root), root, "never outside the project")
    }

    func testSuggestions() throws {
        try Data("// swift-tools-version:5.9".utf8).write(to: root.appendingPathComponent("Package.swift"))
        try Data(#"{"scripts":{"dev":"vite","test":"vitest"}}"#.utf8).write(to: root.appendingPathComponent("package.json"))
        let commands = ProjectConfig.suggestions(for: root).map(\.command)
        XCTAssertEqual(commands, ["swift build", "swift test", "npm run dev", "npm run test", "python3 app.py"])
    }

    func testProblemLocations() {
        let output = """
            Sources/App/main.swift:12:5: error: cannot find 'x' in scope
            /usr/include/stdio.h:3:1: warning: outside the project
            Sources/App/main.swift:3:1: warning: unused variable
              File "\(root.path)/app.py", line 7, in <module>
                at foo (\(root.path)/app.py:9:2)
            missing.swift:1:1: error: no such file
            Sources/App/main.swift:12:5: error: cannot find 'x' in scope
            """
        let found = ProblemParser.parse(output, directory: root, root: root)
        XCTAssertEqual(found.map(\.line), [12, 3, 7, 9])
        XCTAssertEqual(found[0].message, "cannot find 'x' in scope")
        XCTAssertFalse(found[0].isWarning)
        XCTAssertTrue(found[1].isWarning)
        XCTAssertEqual(found[2].file.lastPathComponent, "app.py")
        XCTAssertEqual(found[3].column, 2)
    }
}
