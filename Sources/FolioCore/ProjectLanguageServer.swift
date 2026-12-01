#if os(macOS)
    import Foundation

    /// A language server for a whole project folder (#401): the IDE's open files, diagnostics, completion,
    /// go to definition, hover and rename. Server commands come from `LSPCompleter.specs`; positions are 0-based
    /// lines and UTF-16 columns, as in LSP and NSString.
    public final class ProjectLanguageServer: @unchecked Sendable {
        public struct Position: Hashable, Sendable {
            public var line: Int
            public var character: Int
            public init(line: Int, character: Int) {
                self.line = line
                self.character = character
            }
        }

        public struct Diagnostic: Hashable, Sendable {
            public var line: Int
            public var character: Int
            public var message: String
            public var isError: Bool
        }

        public struct Location: Hashable, Sendable {
            public var file: URL
            public var position: Position
        }

        public struct TextEdit: Hashable, Sendable {
            public var start: Position
            public var end: Position
            public var newText: String
        }

        /// How to install a missing server, per language.
        public static let installHints: [String: String] = [
            "python": "npm install -g pyright", "javascript": "npm install -g typescript typescript-language-server",
            "typescript": "npm install -g typescript typescript-language-server", "rust": "rustup component add rust-analyzer",
            "go": "go install golang.org/x/tools/gopls@latest", "c": "xcode-select --install", "cpp": "xcode-select --install",
            "swift": "xcode-select --install", "kotlin": "brew install kotlin-language-server", "lua": "brew install lua-language-server",
            "java": "brew install jdtls"
        ]

        public let language: String
        public let root: URL
        /// Called on a background queue whenever the server publishes diagnostics for a file.
        public var onDiagnostics: (@Sendable (URL, [Diagnostic]) -> Void)?

        private let process = Process()
        private let input: FileHandle
        private let languageID: String
        private let lock = NSLock()
        private var buffer = Data()
        private var nextID = 1
        private var pending: [Int: (Any?) -> Void] = [:]
        private var versions: [URL: Int] = [:]
        private var initialized = false
        private var initWaiters: [() -> Void] = []

        public var isAlive: Bool { process.isRunning }

        /// Starts the installed server for `language` in `root`; nil when none is installed.
        public init?(language: String, root: URL, locator: InterpreterLocator = .shared) {
            guard let spec = LSPCompleter.specs[language], let command = LSPCompleter.shared.command(for: language) else { return nil }
            self.language = language
            self.root = root
            languageID = spec.languageID
            let stdin = Pipe(), stdout = Pipe()
            process.executableURL = URL(fileURLWithPath: command[0])
            var args = Array(command.dropFirst())
            if language == "java" {
                args += ["-data", FileManager.default.temporaryDirectory.appendingPathComponent("folio-jdtls-\(abs(root.path.hashValue))").path]
            }
            process.arguments = args
            process.currentDirectoryURL = root
            process.environment = locator.environment
            process.standardInput = stdin
            process.standardOutput = stdout
            process.standardError = FileHandle.nullDevice
            input = stdin.fileHandleForWriting
            stdout.fileHandleForReading.readabilityHandler = { [weak self] h in
                let d = h.availableData
                if d.isEmpty {
                    h.readabilityHandler = nil
                    return
                }
                self?.receive(d)
            }
            do { try process.run() } catch { return nil }
            initialize()
        }

        public static func isInstalled(_ language: String) -> Bool { LSPCompleter.shared.supports(language) }
        public static func isSupported(_ language: String) -> Bool { LSPCompleter.specs[language] != nil }

        private func initialize() {
            let uri = root.absoluteString
            let params: [String: Any] = [
                "processId": ProcessInfo.processInfo.processIdentifier,
                "rootUri": uri,
                "rootPath": root.path,
                "workspaceFolders": [["uri": uri, "name": root.lastPathComponent]],
                "capabilities": [
                    "textDocument": [
                        "completion": ["completionItem": ["snippetSupport": false, "documentationFormat": ["plaintext"]], "contextSupport": true],
                        "synchronization": ["didSave": true],
                        "publishDiagnostics": ["relatedInformation": false],
                        "definition": ["linkSupport": false],
                        "hover": ["contentFormat": ["plaintext", "markdown"]],
                        "rename": ["prepareSupport": false]
                    ],
                    "workspace": ["configuration": true, "workspaceFolders": true, "workspaceEdit": ["documentChanges": true]]
                ]
            ]
            request("initialize", params) { [weak self] _ in
                guard let self else { return }
                self.notify("initialized", [:])
                self.lock.lock()
                self.initialized = true
                let waiters = self.initWaiters
                self.initWaiters = []
                self.lock.unlock()
                waiters.forEach { $0() }
            }
        }

        public func shutdown() {
            request("shutdown", nil) { [weak self] _ in self?.notify("exit", nil) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 1) { [process] in
                if process.isRunning { process.terminate() }
            }
        }

        deinit { if process.isRunning { process.terminate() } }

        // MARK: Documents

        public func open(_ file: URL, text: String) {
            lock.lock()
            versions[file] = 1
            lock.unlock()
            whenReady {
                self.notify(
                    "textDocument/didOpen", ["textDocument": ["uri": file.absoluteString, "languageId": self.languageID, "version": 1, "text": text]])
            }
        }

        /// Sends the whole new text (full sync is accepted by every server).
        public func change(_ file: URL, text: String) {
            lock.lock()
            let version = (versions[file] ?? 1) + 1
            versions[file] = version
            lock.unlock()
            whenReady {
                self.notify(
                    "textDocument/didChange",
                    ["textDocument": ["uri": file.absoluteString, "version": version], "contentChanges": [["text": text]]])
            }
        }

        public func save(_ file: URL) { whenReady { self.notify("textDocument/didSave", ["textDocument": ["uri": file.absoluteString]]) } }

        public func close(_ file: URL) {
            lock.lock()
            versions[file] = nil
            lock.unlock()
            whenReady { self.notify("textDocument/didClose", ["textDocument": ["uri": file.absoluteString]]) }
        }

        // MARK: Requests

        public func completion(_ file: URL, at position: Position) async -> [CompletionItem] {
            let result = await ask("textDocument/completion", params(file, position, ["context": ["triggerKind": 1]]))
            let list: [[String: Any]]
            if let dict = result as? [String: Any] { list = dict["items"] as? [[String: Any]] ?? [] } else { list = result as? [[String: Any]] ?? [] }
            return list.compactMap(LSPSession.item)
        }

        public func definition(_ file: URL, at position: Position) async -> [Location] {
            let result = await ask("textDocument/definition", params(file, position))
            let raw: [[String: Any]] = (result as? [[String: Any]]) ?? ((result as? [String: Any]).map { [$0] } ?? [])
            return raw.compactMap { item in
                let uri = (item["uri"] ?? item["targetUri"]) as? String
                let range = (item["range"] ?? item["targetSelectionRange"]) as? [String: Any]
                guard let uri, let url = URL(string: uri), url.isFileURL, let start = Self.position(range?["start"]) else { return nil }
                return Location(file: url, position: start)
            }
        }

        public func hover(_ file: URL, at position: Position) async -> String? {
            guard let result = await ask("textDocument/hover", params(file, position)) as? [String: Any] else { return nil }
            let contents = result["contents"]
            let text: String?
            if let s = contents as? String {
                text = s
            } else if let d = contents as? [String: Any] {
                text = d["value"] as? String
            } else if let list = contents as? [Any] {
                text = list.compactMap { ($0 as? String) ?? (($0 as? [String: Any])?["value"] as? String) }.joined(separator: "\n\n")
            } else {
                text = nil
            }
            let clean = text?.replacingOccurrences(of: "```[a-z]*\n?", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return clean?.isEmpty == false ? clean : nil
        }

        /// The edits a rename needs, per file; empty when the server cannot rename there.
        public func rename(_ file: URL, at position: Position, to newName: String) async -> [URL: [TextEdit]] {
            let result = await ask("textDocument/rename", params(file, position, ["newName": newName]), timeout: 15)
            return Self.workspaceEdit(result)
        }

        static func workspaceEdit(_ result: Any?) -> [URL: [TextEdit]] {
            guard let edit = result as? [String: Any] else { return [:] }
            var out: [URL: [TextEdit]] = [:]
            func add(_ uri: String?, _ edits: [[String: Any]]?) {
                guard let uri, let url = URL(string: uri), url.isFileURL, let edits else { return }
                out[url, default: []] += edits.compactMap { e in
                    let range = e["range"] as? [String: Any]
                    guard let start = position(range?["start"]), let end = position(range?["end"]), let text = e["newText"] as? String else { return nil }
                    return TextEdit(start: start, end: end, newText: text)
                }
            }
            if let changes = edit["changes"] as? [String: [[String: Any]]] {
                for (uri, edits) in changes { add(uri, edits) }
            }
            for change in edit["documentChanges"] as? [[String: Any]] ?? [] {
                add((change["textDocument"] as? [String: Any])?["uri"] as? String, change["edits"] as? [[String: Any]])
            }
            return out
        }

        /// Applies edits to a text, last first so earlier ranges stay valid.
        public static func apply(_ edits: [TextEdit], to text: String) -> String {
            let ns = NSMutableString(string: text)
            let sorted = edits.sorted { ($0.start.line, $0.start.character) > ($1.start.line, $1.start.character) }
            for edit in sorted {
                guard let start = offset(of: edit.start, in: ns), let end = offset(of: edit.end, in: ns), end >= start else { continue }
                ns.replaceCharacters(in: NSRange(location: start, length: end - start), with: edit.newText)
            }
            return ns as String
        }

        /// UTF-16 offset of a 0-based line and column; nil past the end.
        public static func offset(of position: Position, in text: NSString) -> Int? {
            var location = 0
            for _ in 0..<position.line {
                let next = text.range(of: "\n", range: NSRange(location: location, length: text.length - location))
                guard next.location != NSNotFound else { return nil }
                location = NSMaxRange(next)
            }
            let lineEnd = text.lineRange(for: NSRange(location: min(location, text.length), length: 0))
            return min(location + position.character, NSMaxRange(lineEnd))
        }

        /// 0-based line and UTF-16 column of an offset.
        public static func position(of offset: Int, in text: NSString) -> Position {
            let clamped = min(max(offset, 0), text.length)
            let before = text.substring(to: clamped) as NSString
            let line = before.components(separatedBy: "\n").count - 1
            let lastBreak = before.range(of: "\n", options: .backwards)
            return Position(line: line, character: lastBreak.location == NSNotFound ? clamped : clamped - NSMaxRange(lastBreak))
        }

        private static func position(_ value: Any?) -> Position? {
            guard let d = value as? [String: Any], let line = d["line"] as? Int, let character = d["character"] as? Int else { return nil }
            return Position(line: line, character: character)
        }

        private func params(_ file: URL, _ position: Position, _ extra: [String: Any] = [:]) -> [String: Any] {
            var p: [String: Any] = ["textDocument": ["uri": file.absoluteString], "position": ["line": position.line, "character": position.character]]
            for (k, v) in extra { p[k] = v }
            return p
        }

        // MARK: JSON-RPC

        private func whenReady(_ body: @escaping () -> Void) {
            lock.lock()
            if initialized {
                lock.unlock()
                body()
            } else {
                initWaiters.append(body)
                lock.unlock()
            }
        }

        private func ask(_ method: String, _ params: [String: Any], timeout: TimeInterval = 6) async -> Any? {
            let box: JSONBox = await withCheckedContinuation { (cont: CheckedContinuation<JSONBox, Never>) in
                let once = ProjectOnce()
                whenReady { [weak self] in
                    guard let self else { return once.run { cont.resume(returning: JSONBox(nil)) } }
                    let id = self.request(method, params) { value in once.run { cont.resume(returning: JSONBox(value)) } }
                    DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [weak self] in
                        once.run {
                            self?.dropPending(id)
                            cont.resume(returning: JSONBox(nil))
                        }
                    }
                }
                // A server that never finishes starting must not hang the caller.
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout + 15) { once.run { cont.resume(returning: JSONBox(nil)) } }
            }
            return box.value
        }

        private func dropPending(_ id: Int) {
            lock.lock()
            pending[id] = nil
            lock.unlock()
        }

        @discardableResult
        private func request(_ method: String, _ params: Any?, completion: @escaping (Any?) -> Void) -> Int {
            lock.lock()
            let id = nextID
            nextID += 1
            pending[id] = completion
            lock.unlock()
            var msg: [String: Any] = ["jsonrpc": "2.0", "id": id, "method": method]
            if let params { msg["params"] = params }
            send(msg)
            return id
        }

        private func notify(_ method: String, _ params: Any?) {
            var msg: [String: Any] = ["jsonrpc": "2.0", "method": method]
            if let params { msg["params"] = params }
            send(msg)
        }

        private func send(_ msg: [String: Any]) {
            guard process.isRunning, let body = try? JSONSerialization.data(withJSONObject: msg) else { return }
            if ProcessInfo.processInfo.environment["FOLIO_LSP_DEBUG"] != nil {
                FileHandle.standardError.write(Data("LSP -> \(String(decoding: body.prefix(400), as: UTF8.self))\n".utf8))
            }
            var data = Data("Content-Length: \(body.count)\r\n\r\n".utf8)
            data.append(body)
            try? input.write(contentsOf: data)
        }

        private func receive(_ chunk: Data) {
            lock.lock()
            buffer.append(chunk)
            var messages: [[String: Any]] = []
            while let headerEnd = buffer.range(of: Data("\r\n\r\n".utf8)) {
                let header = String(decoding: buffer[buffer.startIndex..<headerEnd.lowerBound], as: UTF8.self)
                guard let lengthLine = header.split(separator: "\r\n").first(where: { $0.lowercased().hasPrefix("content-length:") }),
                    let length = Int(lengthLine.split(separator: ":")[1].trimmingCharacters(in: .whitespaces))
                else {
                    buffer.removeAll()
                    break
                }
                let start = headerEnd.upperBound
                guard buffer.distance(from: start, to: buffer.endIndex) >= length else { break }
                let end = buffer.index(start, offsetBy: length)
                if let obj = try? JSONSerialization.jsonObject(with: buffer[start..<end]) as? [String: Any] { messages.append(obj) }
                buffer.removeSubrange(buffer.startIndex..<end)
            }
            lock.unlock()
            for m in messages { handle(m) }
        }

        private func handle(_ m: [String: Any]) {
            if ProcessInfo.processInfo.environment["FOLIO_LSP_DEBUG"] != nil {
                FileHandle.standardError.write(
                    Data("LSP <- \((try? JSONSerialization.data(withJSONObject: m)).map { String(decoding: $0, as: UTF8.self) }?.prefix(600) ?? "")\n".utf8))
            }
            if let method = m["method"] as? String {
                if method == "textDocument/publishDiagnostics", let p = m["params"] as? [String: Any] {
                    publish(p)
                    return
                }
                // Requests from the server need an answer or some servers stall.
                guard let id = m["id"] else { return }
                var result: Any = NSNull()
                if method == "workspace/configuration", let items = (m["params"] as? [String: Any])?["items"] as? [Any] {
                    result = items.map { _ in NSNull() }
                }
                send(["jsonrpc": "2.0", "id": id, "result": result])
                return
            }
            guard let id = m["id"] as? Int else { return }
            lock.lock()
            let cb = pending.removeValue(forKey: id)
            lock.unlock()
            cb?(m["result"])
        }

        private func publish(_ p: [String: Any]) {
            guard let uri = p["uri"] as? String, let url = URL(string: uri), url.isFileURL else { return }
            let list = (p["diagnostics"] as? [[String: Any]] ?? []).compactMap { d -> Diagnostic? in
                guard let start = Self.position((d["range"] as? [String: Any])?["start"]), let message = d["message"] as? String else { return nil }
                // Severity 1 = error, 2 = warning; hints and infos (3, 4) are left out.
                let severity = d["severity"] as? Int ?? 1
                guard severity <= 2 else { return nil }
                return Diagnostic(line: start.line, character: start.character, message: message, isError: severity == 1)
            }
            onDiagnostics?(url, list)
        }
    }

    private final class ProjectOnce: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func run(_ body: () -> Void) {
            lock.lock()
            if done {
                lock.unlock()
                return
            }
            done = true
            lock.unlock()
            body()
        }
    }
#endif
