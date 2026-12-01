import Foundation

/// A saved way to build, test or start a project (#399), stored in `.folio-project.json` at the project root so it
/// travels with the folder (and with git, if the user wants).
public struct RunConfiguration: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    /// Run by the login shell (`zsh -l -c`), so pipes, `&&` and the user's PATH work as in Terminal.
    public var command: String
    /// Relative to the project root; empty means the root.
    public var directory: String
    public var environment: [String: String]

    public init(id: UUID = UUID(), name: String, command: String, directory: String = "", environment: [String: String] = [:]) {
        self.id = id
        self.name = name
        self.command = command
        self.directory = directory
        self.environment = environment
    }

    /// The working folder; a path that leaves the project falls back to the root.
    public func workingDirectory(in root: URL) -> URL {
        guard !directory.isEmpty else { return root }
        let url = root.appendingPathComponent(directory).standardizedFileURL
        return ProjectFiles.isInside(url, root: root) ? url : root
    }
}

public struct ProjectConfig: Codable, Equatable, Sendable {
    public var runConfigurations: [RunConfiguration] = []
    public static let fileName = ".folio-project.json"

    public init(runConfigurations: [RunConfiguration] = []) { self.runConfigurations = runConfigurations }

    public static func load(from root: URL) -> ProjectConfig {
        guard let data = try? Data(contentsOf: root.appendingPathComponent(fileName)),
            let config = try? JSONDecoder().decode(ProjectConfig.self, from: data)
        else { return ProjectConfig() }
        return config
    }

    public func save(to root: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(self).write(to: root.appendingPathComponent(Self.fileName), options: [.atomic])
    }

    /// Typical commands for the kind of project found in the folder, offered when there are no saved ones yet.
    public static func suggestions(for root: URL) -> [RunConfiguration] {
        let fm = FileManager.default
        func has(_ name: String) -> Bool { fm.fileExists(atPath: root.appendingPathComponent(name).path) }
        var out: [RunConfiguration] = []
        if has("Package.swift") {
            out += [.init(name: "Swift bauen", command: "swift build"), .init(name: "Swift testen", command: "swift test")]
        }
        if has("package.json"), let data = try? Data(contentsOf: root.appendingPathComponent("package.json")),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let scripts = json["scripts"] as? [String: Any]
        {
            let runner = has("pnpm-lock.yaml") ? "pnpm" : has("yarn.lock") ? "yarn" : "npm run"
            out += scripts.keys.sorted().prefix(6).map { .init(name: "\(runner) \($0)", command: "\(runner) \($0)") }
        }
        if has("Cargo.toml") { out += [.init(name: "Cargo bauen", command: "cargo build"), .init(name: "Cargo testen", command: "cargo test")] }
        if has("go.mod") { out += [.init(name: "Go bauen", command: "go build ./..."), .init(name: "Go testen", command: "go test ./...")] }
        if has("Makefile") { out.append(.init(name: "make", command: "make")) }
        if has("pyproject.toml") || has("pytest.ini") { out.append(.init(name: "pytest", command: "python3 -m pytest")) }
        for main in ["main.py", "app.py"] where has(main) { out.append(.init(name: "python3 \(main)", command: "python3 \(main)")) }
        return out
    }
}

/// A file position in a build or run's output (#399): compilers, Python tracebacks, Node stacks.
public struct ProblemLocation: Hashable, Sendable {
    public var file: URL
    public var line: Int
    public var column: Int?
    public var message: String
    public var isWarning: Bool

    public init(file: URL, line: Int, column: Int?, message: String, isWarning: Bool) {
        self.file = file
        self.line = line
        self.column = column
        self.message = message
        self.isWarning = isWarning
    }
}

public enum ProblemParser {
    private static let compiler = try! NSRegularExpression(
        pattern: #"^\s*([^\s:"'()]+\.[A-Za-z0-9]+):(\d+)(?::(\d+))?:\s*(?:(fatal error|error|warning|note):\s*)?(.*)$"#)
    private static let python = try! NSRegularExpression(pattern: #"File "([^"]+)", line (\d+)"#)
    private static let stack = try! NSRegularExpression(pattern: #"\(?((?:/|\./)[^\s:()]+):(\d+):(\d+)\)?\s*$"#)
    private static let rust = try! NSRegularExpression(pattern: #"-->\s*([^\s:]+):(\d+):(\d+)"#)

    /// Every position in `output` that points to an existing file inside the project.
    public static func parse(_ output: String, directory: URL, root: URL) -> [ProblemLocation] {
        var out: [ProblemLocation] = []
        var seen = Set<String>()
        for line in output.split(separator: "\n", omittingEmptySubsequences: true).prefix(20_000) {
            let text = String(line)
            guard let found = locate(text) else { continue }
            let url = found.path.hasPrefix("/") ? URL(fileURLWithPath: found.path) : directory.appendingPathComponent(found.path).standardizedFileURL
            guard FileManager.default.fileExists(atPath: url.path), ProjectFiles.isInside(url, root: root) else { continue }
            let key = "\(url.path):\(found.line):\(found.column ?? 0)"
            guard seen.insert(key).inserted else { continue }
            let file = root.appendingPathComponent(ProjectFiles.relativePath(url, root: root))
            out.append(ProblemLocation(file: file, line: found.line, column: found.column, message: found.message, isWarning: found.isWarning))
        }
        return out
    }

    private struct Found {
        var path: String
        var line: Int
        var column: Int?
        var message: String
        var isWarning: Bool
    }

    private static func locate(_ text: String) -> Found? {
        let ns = text as NSString
        let all = NSRange(location: 0, length: ns.length)
        func group(_ m: NSTextCheckingResult, _ i: Int) -> String? {
            m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i))
        }
        if let m = compiler.firstMatch(in: text, range: all), let path = group(m, 1), let line = group(m, 2).flatMap(Int.init) {
            let kind = group(m, 4) ?? ""
            return Found(
                path: path, line: line, column: group(m, 3).flatMap(Int.init), message: group(m, 5) ?? "",
                isWarning: kind == "warning" || kind == "note")
        }
        for regex in [python, rust, stack] {
            if let m = regex.firstMatch(in: text, range: all), let path = group(m, 1), let line = group(m, 2).flatMap(Int.init) {
                let column = m.numberOfRanges > 3 ? group(m, 3).flatMap(Int.init) : nil
                return Found(path: path, line: line, column: column, message: text.trimmingCharacters(in: .whitespaces), isWarning: false)
            }
        }
        return nil
    }
}
