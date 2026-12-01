import Foundation

#if os(macOS)

    /// The installed `git`, driven for the IDE's Git side (#400). Folio keeps no credentials: pull and push use whatever
    /// the user's git already uses (keychain helper, SSH agent). Nothing ever waits for typed input.
    public struct GitClient: Sendable {
        public let root: URL
        public var executable = "/usr/bin/git"
        public static let timeout: TimeInterval = 120

        public init(root: URL) { self.root = root }

        public struct Output: Sendable {
            public var status: Int32
            public var stdout: String
            public var stderr: String
            public var succeeded: Bool { status == 0 }
        }

        public enum GitError: LocalizedError, Equatable {
            case failed(String)
            case timedOut
            public var errorDescription: String? {
                switch self {
                case .failed(let message): return message.isEmpty ? "git ist fehlgeschlagen." : message
                case .timedOut: return "git hat nicht rechtzeitig geantwortet."
                }
            }
        }

        /// Runs git with the given arguments in the project; throws with git's own message when it fails.
        @discardableResult
        public func run(_ arguments: [String], input: String? = nil, timeout: TimeInterval = GitClient.timeout) throws -> Output {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = ["-c", "core.quotepath=off", "-c", "color.ui=false"] + arguments
            process.currentDirectoryURL = root
            var env = ProcessInfo.processInfo.environment
            env["GIT_TERMINAL_PROMPT"] = "0"
            env["GIT_EDITOR"] = "true"
            env["GIT_OPTIONAL_LOCKS"] = "0"
            env["LC_ALL"] = "C"
            process.environment = env
            let out = Pipe(), err = Pipe(), inPipe = Pipe()
            process.standardOutput = out
            process.standardError = err
            process.standardInput = inPipe
            let collected = Collected()
            out.fileHandleForReading.readabilityHandler = { h in collected.add(h.availableData, error: false) }
            err.fileHandleForReading.readabilityHandler = { h in collected.add(h.availableData, error: true) }
            let done = DispatchSemaphore(value: 0)
            process.terminationHandler = { _ in done.signal() }
            try process.run()
            if let input { inPipe.fileHandleForWriting.write(Data(input.utf8)) }
            try? inPipe.fileHandleForWriting.close()
            if done.wait(timeout: .now() + timeout) == .timedOut {
                process.terminate()
                throw GitError.timedOut
            }
            out.fileHandleForReading.readabilityHandler = nil
            err.fileHandleForReading.readabilityHandler = nil
            collected.add(out.fileHandleForReading.readDataToEndOfFile(), error: false)
            collected.add(err.fileHandleForReading.readDataToEndOfFile(), error: true)
            let result = Output(status: process.terminationStatus, stdout: collected.stdout, stderr: collected.stderr)
            guard result.succeeded else {
                throw GitError.failed(result.stderr.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").suffix(4).joined(separator: "\n"))
            }
            return result
        }

        private final class Collected: @unchecked Sendable {
            private let lock = NSLock()
            private var out = Data(), err = Data()
            func add(_ data: Data, error: Bool) {
                guard !data.isEmpty else { return }
                lock.lock()
                if error { err.append(data) } else { out.append(data) }
                lock.unlock()
            }
            var stdout: String { lock.withLock { String(decoding: out, as: UTF8.self) } }
            var stderr: String { lock.withLock { String(decoding: err, as: UTF8.self) } }
        }

        // MARK: Status

        public struct Change: Hashable, Sendable, Identifiable {
            public enum Kind: String, Sendable { case modified = "M", added = "A", deleted = "D", renamed = "R", untracked = "?", conflict = "U" }
            public var path: String
            public var staged: Kind?
            public var unstaged: Kind?
            public var id: String { path }
        }

        public struct Status: Equatable, Sendable {
            public var branch: String?
            public var upstream: String?
            public var ahead = 0
            public var behind = 0
            public var changes: [Change] = []
            public init() {}
        }

        /// Whether the project is a git work tree at all.
        public var isRepository: Bool { (try? run(["rev-parse", "--is-inside-work-tree"], timeout: 10))?.stdout.hasPrefix("true") == true }

        public func status() throws -> Status { Self.parseStatus(try run(["status", "--porcelain=v2", "--branch", "-z", "--untracked-files=all"]).stdout) }

        /// `git status --porcelain=v2 --branch -z`.
        static func parseStatus(_ text: String) -> Status {
            var status = Status()
            let fields = text.split(separator: "\0", omittingEmptySubsequences: true).map(String.init)
            var i = 0
            while i < fields.count {
                let line = fields[i]
                i += 1
                if line.hasPrefix("# ") {
                    readHeader(line, into: &status)
                } else if let change = change(from: line) {
                    status.changes.append(change)
                    if line.hasPrefix("2 ") { i += 1 }  // the original path of a rename follows
                }
            }
            status.changes.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
            return status
        }

        /// `# branch.head`, `# branch.upstream` and `# branch.ab +ahead -behind`.
        private static func readHeader(_ line: String, into status: inout Status) {
            if line.hasPrefix("# branch.head ") {
                let name = String(line.dropFirst("# branch.head ".count))
                status.branch = name == "(detached)" ? nil : name
            } else if line.hasPrefix("# branch.upstream ") {
                status.upstream = String(line.dropFirst("# branch.upstream ".count))
            } else if line.hasPrefix("# branch.ab ") {
                let parts = line.split(separator: " ")
                guard parts.count >= 4 else { return }
                status.ahead = Int(parts[2].dropFirst()) ?? 0
                status.behind = Int(parts[3].dropFirst()) ?? 0
            }
        }

        /// One entry: ordinary (`1`), renamed (`2`), unmerged (`u`) or untracked (`?`); the path is the last field.
        private static func change(from line: String) -> Change? {
            if line.hasPrefix("? ") { return Change(path: String(line.dropFirst(2)), staged: nil, unstaged: .untracked) }
            let fieldsBeforePath = ["1 ": 8, "2 ": 9, "u ": 10]
            guard let split = fieldsBeforePath.first(where: { line.hasPrefix($0.key) })?.value else { return nil }
            let parts = line.split(separator: " ", maxSplits: split)
            guard let xy = parts.dropFirst().first, xy.count == 2, let path = parts.last else { return nil }
            if line.hasPrefix("u ") { return Change(path: String(path), staged: nil, unstaged: .conflict) }
            return Change(path: String(path), staged: kind(xy.first!), unstaged: kind(xy.last!))
        }

        private static func kind(_ c: Character) -> Change.Kind? {
            switch c {
            case "M", "T": return .modified
            case "A": return .added
            case "D": return .deleted
            case "R", "C": return .renamed
            case "U": return .conflict
            default: return nil
            }
        }

        // MARK: Actions

        public func diff(_ path: String, staged: Bool) throws -> String {
            let change = try status().changes.first { $0.path == path }
            if change?.unstaged == .untracked {
                // New files have no diff against the index; show them as all added.
                let text = (try? ProjectFiles.read(root.appendingPathComponent(path)).text) ?? ""
                return text.split(separator: "\n", omittingEmptySubsequences: false).map { "+" + $0 }.joined(separator: "\n")
            }
            return try run(["diff"] + (staged ? ["--cached"] : []) + ["--", path]).stdout
        }

        public func stage(_ paths: [String]) throws { try run(["add", "--"] + paths) }
        public func unstage(_ paths: [String]) throws { try run(["restore", "--staged", "--"] + paths) }

        /// Commits what is staged; the message goes through stdin, so quotes and newlines need no escaping.
        public func commit(message: String) throws {
            try run(["commit", "-F", "-"], input: message)
        }

        public func branches() throws -> [String] {
            try run(["branch", "--format=%(refname:short)"]).stdout.split(separator: "\n").map(String.init)
        }

        public func switchBranch(_ name: String, create: Bool = false) throws {
            // A name that starts with "-" would be read as an option.
            guard !name.hasPrefix("-"), !name.isEmpty else { throw GitError.failed("Ungültiger Branch-Name.") }
            if create { try run(["check-ref-format", "--branch", name]) }
            try run(["switch"] + (create ? ["-c"] : []) + [name])
        }

        public func pull() throws -> String { try run(["pull", "--ff-only"], timeout: 300).stderr }
        public func push() throws -> String {
            let status = try status()
            // A new branch gets its upstream on the first push.
            let args = status.upstream == nil && status.branch != nil ? ["push", "-u", "origin", status.branch!] : ["push"]
            return try run(args, timeout: 300).stderr
        }
    }
#endif
