import Foundation

/// File access for the IDE's project window (#397): the folder tree, which files open as text, their language.
public enum ProjectFiles {
    /// Folders and files the tree leaves out: tool caches and dependencies that nobody edits by hand.
    public static let ignoredNames: Set<String> = [
        ".git", ".build", ".swiftpm", "node_modules", ".DS_Store", "DerivedData", "__pycache__", ".venv", "venv",
        ".mypy_cache", ".pytest_cache", ".gradle", ".idea", "target", "dist", ".next", ".folio"
    ]
    /// Larger files open read-only: the editor colours the whole text and would stall on huge logs or dumps.
    public static let editableBytes = 5 << 20
    /// Above this a file does not open at all.
    public static let maxBytes = 50 << 20

    public struct Entry: Identifiable, Hashable, Sendable {
        public var url: URL
        public var isFolder: Bool
        public var id: URL { url }
        public var name: String { url.lastPathComponent }
    }

    /// The direct children of a folder: folders first, then files, each alphabetically like the Finder.
    public static func children(of folder: URL, showHidden: Bool = false) -> [Entry] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        return urls.compactMap { url -> Entry? in
            let name = url.lastPathComponent
            guard !ignoredNames.contains(name), showHidden || !name.hasPrefix(".") || name == ".gitignore" || name == ".env.example"
            else { return nil }
            let values = try? url.resourceValues(forKeys: Set(keys))
            // A link to a folder is shown as a file: following it could leave the project or loop.
            let isFolder = values?.isDirectory == true && values?.isSymbolicLink != true
            return Entry(url: url, isFolder: isFolder)
        }
        .sorted { a, b in
            a.isFolder != b.isFolder ? a.isFolder : a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    public enum OpenError: LocalizedError, Equatable {
        case tooLarge(Int)
        case binary
        case unreadable(String)

        public var errorDescription: String? {
            switch self {
            case .tooLarge(let bytes):
                return "Die Datei ist zu groß für den Editor (\(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)))."
            case .binary: return "Das ist keine Textdatei."
            case .unreadable(let reason): return "Die Datei lässt sich nicht lesen: \(reason)"
            }
        }
    }

    public struct TextFile: Equatable, Sendable {
        public var text: String
        public var encoding: String.Encoding
        public var readOnly: Bool
        public var modified: Date?
    }

    /// Reads a file as text. UTF-8 first, then UTF-16 with a byte order mark, then Latin-1 for old files;
    /// a NUL byte early in the file means binary.
    public static func read(_ url: URL) throws -> TextFile {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let size = values?.fileSize ?? 0
        guard size <= maxBytes else { throw OpenError.tooLarge(size) }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw OpenError.unreadable(error.localizedDescription)
        }
        let modified = values?.contentModificationDate
        let readOnly = data.count > editableBytes || !FileManager.default.isWritableFile(atPath: url.path)
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]), let text = String(data: data, encoding: .utf16) {
            return TextFile(text: text, encoding: .utf16, readOnly: readOnly, modified: modified)
        }
        if data.prefix(8192).contains(0) { throw OpenError.binary }
        if let text = String(data: data, encoding: .utf8) {
            return TextFile(text: text, encoding: .utf8, readOnly: readOnly, modified: modified)
        }
        if let text = String(data: data, encoding: .isoLatin1) {
            return TextFile(text: text, encoding: .isoLatin1, readOnly: readOnly, modified: modified)
        }
        throw OpenError.binary
    }

    /// Writes text back in the encoding it was read with; characters Latin-1 cannot hold switch the file to UTF-8.
    @discardableResult
    public static func write(_ text: String, to url: URL, encoding: String.Encoding) throws -> String.Encoding {
        let used = text.data(using: encoding) == nil ? String.Encoding.utf8 : encoding
        guard let data = text.data(using: used) else { throw OpenError.unreadable("Kodierung") }
        try data.write(to: url, options: [.atomic])
        return used
    }

    /// The highlighting language of a file, from its extension or a few well-known names.
    public static func language(for url: URL) -> String {
        let names = ["Makefile": "bash", "Dockerfile": "bash", "Package.swift": "swift", "Gemfile": "ruby", "Podfile": "ruby"]
        if let byName = names[url.lastPathComponent] { return byName }
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty else { return "plain" }
        if let spec = Languages.all.first(where: { $0.fileExtension == ext }) { return spec.id }
        let more = [
            "h": "c", "hpp": "cpp", "cc": "cpp", "cxx": "cpp", "m": "c", "mm": "cpp", "jsx": "javascript", "tsx": "typescript",
            "mjs": "javascript", "cjs": "javascript", "zsh": "bash", "bash": "bash", "yaml": "yaml", "toml": "plain",
            "markdown": "markdown", "htm": "html", "kts": "kotlin", "pyw": "python"
        ]
        if let id = more[ext] { return Languages.spec(for: id).id }
        return Languages.spec(for: ext).id
    }

    /// A name for a new file or folder that is not taken yet: „Neue Datei.txt“, „Neue Datei 2.txt“ …
    public static func freeURL(in folder: URL, name: String) -> URL {
        let first = folder.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: first.path) else { return first }
        let ext = first.pathExtension
        let base = first.deletingPathExtension().lastPathComponent
        for n in 2... {
            let candidate = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
        }
        return first
    }

    /// The path of `url` below `root` for display („Sources/App/main.swift“); /tmp and /private/tmp count as the same.
    public static func relativePath(_ url: URL, root: URL) -> String {
        let base = root.resolvingSymlinksInPath().standardizedFileURL.path
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        let prefix = base.hasSuffix("/") ? base : base + "/"
        return path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
    }

    /// Whether `url` lies inside `root` (after resolving links), so tree actions never reach outside the project.
    public static func isInside(_ url: URL, root: URL) -> Bool {
        let base = root.resolvingSymlinksInPath().standardizedFileURL.path
        let path = url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
            .appendingPathComponent(url.lastPathComponent).path
        return path == base || path.hasPrefix(base.hasSuffix("/") ? base : base + "/")
    }
}
