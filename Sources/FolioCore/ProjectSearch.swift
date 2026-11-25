import Foundation

/// Search and replace across a project (#398): every text file below the root, without the folders the tree hides.
public struct ProjectSearch: Sendable {
    public var query: String
    public var caseSensitive = false
    public var wholeWord = false
    public var regex = false
    /// Comma-separated file patterns such as `*.swift, *.py`; empty means all files.
    public var include = ""

    /// More hits than this stop the search, so a one-letter query cannot flood the window.
    public static let maxMatches = 5000

    public init(query: String, caseSensitive: Bool = false, wholeWord: Bool = false, regex: Bool = false, include: String = "") {
        self.query = query
        self.caseSensitive = caseSensitive
        self.wholeWord = wholeWord
        self.regex = regex
        self.include = include
    }

    public struct Match: Hashable, Sendable {
        public var file: URL
        /// 1-based.
        public var line: Int
        /// Range in the whole file (UTF-16), to select it in the editor.
        public var range: NSRange
        public var lineText: String
        /// Range of the hit inside `lineText` (UTF-16).
        public var lineRange: NSRange
    }

    public struct Result: Sendable {
        public var matches: [Match] = []
        public var filesSearched = 0
        public var truncated = false
        public init() {}
        public var files: [URL] {
            var seen = Set<URL>()
            return matches.compactMap { seen.insert($0.file).inserted ? $0.file : nil }
        }
    }

    public enum SearchError: LocalizedError, Equatable {
        case badPattern(String)
        public var errorDescription: String? {
            if case .badPattern(let reason) = self { return "Ungültiger regulärer Ausdruck: \(reason)" }
            return nil
        }
    }

    public func expression() throws -> NSRegularExpression {
        var pattern = regex ? query : NSRegularExpression.escapedPattern(for: query)
        if wholeWord { pattern = "\\b(?:\(pattern))\\b" }
        do {
            return try NSRegularExpression(pattern: pattern, options: caseSensitive ? [] : [.caseInsensitive])
        } catch {
            throw SearchError.badPattern(error.localizedDescription)
        }
    }

    /// Every searchable file, sorted by path.
    public func files(in root: URL) -> [URL] {
        let patterns = include.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var out: [URL] = []
        let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey], options: [.skipsHiddenFiles])
        while let url = e?.nextObject() as? URL {
            if ProjectFiles.ignoredNames.contains(url.lastPathComponent) {
                e?.skipDescendants()
                continue
            }
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true, (values?.fileSize ?? 0) <= ProjectFiles.editableBytes else { continue }
            if !patterns.isEmpty, !patterns.contains(where: { Self.glob($0, matches: url.lastPathComponent) }) { continue }
            // Spelled below `root` as given (the enumerator may answer /private/var for /var), so hits match open tabs.
            out.append(root.appendingPathComponent(ProjectFiles.relativePath(url, root: root)))
        }
        return out.sorted { $0.path < $1.path }
    }

    /// Runs the search; checks for cancellation between files.
    public func run(in root: URL) throws -> Result {
        guard !query.isEmpty else { return Result() }
        let expression = try expression()
        var result = Result()
        for file in files(in: root) {
            if Task.isCancelled { break }
            guard let text = try? ProjectFiles.read(file).text else { continue }
            result.filesSearched += 1
            for match in Self.matches(of: expression, in: text, file: file) {
                guard result.matches.count < Self.maxMatches else {
                    result.truncated = true
                    return result
                }
                result.matches.append(match)
            }
        }
        return result
    }

    /// The hits in one text (also used for open tabs whose text differs from the file).
    public static func matches(of expression: NSRegularExpression, in text: String, file: URL) -> [Match] {
        let ns = text as NSString
        var out: [Match] = []
        var line = 1
        var scanned = 0
        expression.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { hit, _, stop in
            guard let hit, hit.range.length > 0 else { return }
            // Count line breaks up to the hit, continuing from the last one.
            line += Self.lineBreaks(in: ns, from: scanned, to: hit.range.location)
            scanned = hit.range.location
            let lineRange = ns.lineRange(for: NSRange(location: hit.range.location, length: 0))
            var lineText = ns.substring(with: lineRange)
            while lineText.hasSuffix("\n") || lineText.hasSuffix("\r") { lineText.removeLast() }
            let inLine = NSRange(
                location: hit.range.location - lineRange.location, length: min(hit.range.length, (lineText as NSString).length - (hit.range.location - lineRange.location)))
            out.append(Match(file: file, line: line, range: hit.range, lineText: lineText, lineRange: inLine))
            if out.count > maxMatches { stop.pointee = true }
        }
        return out
    }

    private static func lineBreaks(in text: NSString, from: Int, to: Int) -> Int {
        var count = 0
        var i = from
        while i < to {
            if text.character(at: i) == 10 { count += 1 }
            i += 1
        }
        return count
    }

    /// Replaces every hit in the text; `$1` refers to groups when searching with a regular expression.
    public func replacing(in text: String, with replacement: String) throws -> (text: String, count: Int) {
        let expression = try expression()
        let range = NSRange(location: 0, length: (text as NSString).length)
        let count = expression.numberOfMatches(in: text, range: range)
        guard count > 0 else { return (text, 0) }
        let template = regex ? replacement : NSRegularExpression.escapedTemplate(for: replacement)
        return (expression.stringByReplacingMatches(in: text, range: range, withTemplate: template), count)
    }

    /// `*.swift`, `Package.*`, `main.py`: `*` stands for any characters, `?` for one.
    static func glob(_ pattern: String, matches name: String) -> Bool {
        let escaped = NSRegularExpression.escapedPattern(for: pattern).replacingOccurrences(of: "\\*", with: ".*")
            .replacingOccurrences(of: "\\?", with: ".")
        return name.range(of: "^\(escaped)$", options: [.regularExpression, .caseInsensitive]) != nil
    }
}
