import AppKit
import Combine
import FolioCore

/// Search and replace across the project window's folder (#398).
@MainActor
final class ProjectSearchModel: ObservableObject {
    @Published var query = ""
    @Published var replacement = ""
    @Published var caseSensitive = false
    @Published var wholeWord = false
    @Published var regex = false
    @Published var include = ""
    @Published private(set) var result = ProjectSearch.Result()
    @Published private(set) var isSearching = false
    @Published private(set) var error: String?
    private var task: Task<Void, Never>?
    private unowned let workspace: ProjectWorkspace

    init(workspace: ProjectWorkspace) { self.workspace = workspace }

    var search: ProjectSearch {
        ProjectSearch(query: query, caseSensitive: caseSensitive, wholeWord: wholeWord, regex: regex, include: include)
    }

    /// Starts a new search in the background; a running one is cancelled. Open tabs count with their unsaved text.
    func run() {
        task?.cancel()
        error = nil
        guard !query.isEmpty else {
            result = ProjectSearch.Result()
            return
        }
        do {
            _ = try search.expression()
        } catch {
            self.error = error.localizedDescription
            return
        }
        isSearching = true
        let search = self.search, root = workspace.root
        let open = Dictionary(uniqueKeysWithValues: workspace.tabs.filter(\.isDirty).map { ($0.url, $0.text) })
        task = Task {
            let found = await Task.detached(priority: .userInitiated) { () -> ProjectSearch.Result in
                var result = (try? search.run(in: root)) ?? ProjectSearch.Result()
                // Unsaved tabs: search their current text instead of the file on disk.
                guard !open.isEmpty, let expression = try? search.expression() else { return result }
                result.matches.removeAll { open[$0.file] != nil }
                for (url, text) in open where ProjectFiles.isInside(url, root: root) {
                    result.matches += ProjectSearch.matches(of: expression, in: text, file: url)
                }
                result.matches.sort { ($0.file.path, $0.range.location) < ($1.file.path, $1.range.location) }
                return result
            }.value
            guard !Task.isCancelled else { return }
            result = found
            isSearching = false
        }
    }

    func cancel() {
        task?.cancel()
        isSearching = false
    }

    /// Opens the file and selects the hit.
    func reveal(_ match: ProjectSearch.Match) {
        workspace.open(match.file)
        guard let tab = workspace.tabs.first(where: { $0.url == match.file }) else { return }
        select(match.range, in: tab, attempts: 10)
    }

    private func select(_ range: NSRange, in tab: ProjectTab, attempts: Int) {
        guard let tv = FormattingController.shared.codeView(for: tab.block.id), tv.window != nil else {
            if attempts > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.select(range, in: tab, attempts: attempts - 1) }
            }
            return
        }
        let length = (tv.string as NSString).length
        guard NSMaxRange(range) <= length else { return }
        tv.window?.makeFirstResponder(tv)
        tv.setSelectedRange(range)
        tv.scrollRangeToVisible(range)
        tv.showFindIndicator(for: range)
    }

    /// Replaces in the given files (all hits when nil). Open tabs change in the editor (undoable, then saved with ⌘S);
    /// closed files are written right away. Returns the number of replacements.
    @discardableResult
    func replace(in files: [URL]? = nil) -> Int {
        let search = self.search
        var total = 0
        for file in files ?? result.files {
            do {
                if let tab = workspace.tabs.first(where: { $0.url == file }) {
                    guard !tab.readOnly else { continue }
                    let (text, count) = try search.replacing(in: tab.text, with: replacement)
                    guard count > 0 else { continue }
                    tab.replaceAll(with: text)
                    total += count
                } else {
                    let read = try ProjectFiles.read(file)
                    guard !read.readOnly else { continue }
                    let (text, count) = try search.replacing(in: read.text, with: replacement)
                    guard count > 0 else { continue }
                    try ProjectFiles.write(text, to: file, encoding: read.encoding)
                    total += count
                }
            } catch {
                self.error = "„\(file.lastPathComponent)“: \(error.localizedDescription)"
            }
        }
        workspace.message = total == 1 ? "1 Stelle ersetzt." : "\(total) Stellen ersetzt."
        run()
        return total
    }
}
