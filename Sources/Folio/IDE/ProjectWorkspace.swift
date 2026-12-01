import AppKit
import Combine
import FolioCore

/// One open file in a project window: its text lives in a code block model, so the IDE uses the same editor,
/// highlighting, completion and find bar as code blocks in notes (#397).
@MainActor
final class ProjectTab: ObservableObject, Identifiable {
    let block = BlockModel(kind: .code)
    @Published private(set) var url: URL
    @Published private(set) var isDirty = false
    @Published private(set) var readOnly: Bool
    private(set) var encoding: String.Encoding
    private(set) var modified: Date?
    nonisolated let id = UUID()
    var name: String { url.lastPathComponent }

    init(url: URL, file: ProjectFiles.TextFile) {
        self.url = url
        readOnly = file.readOnly
        encoding = file.encoding
        modified = file.modified
        block.language = ProjectFiles.language(for: url)
        block.storage.setAttributedString(NSAttributedString(string: file.text))
    }

    var text: String { block.storage.string }

    /// Replaces the whole text as one undoable edit (search and replace, #398).
    func replaceAll(with text: String) {
        guard !readOnly else { return }
        if let tv = FormattingController.shared.codeView(for: block.id), tv.textStorage === block.storage {
            let all = NSRange(location: 0, length: block.storage.length)
            if tv.shouldChangeText(in: all, replacementString: text) {
                block.storage.replaceCharacters(in: all, with: text)
                tv.didChangeText()
            }
        } else {
            block.storage.replaceCharacters(in: NSRange(location: 0, length: block.storage.length), with: text)
            block.revision += 1
        }
        isDirty = true
    }

    func markChanged() { if !readOnly, !isDirty { isDirty = true } }

    func save() throws {
        guard isDirty, !readOnly else { return }
        encoding = try ProjectFiles.write(text, to: url, encoding: encoding)
        modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        isDirty = false
    }

    /// The file changed on disk since it was read or saved.
    var changedOutside: Bool {
        guard let now = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return false }
        return modified.map { now > $0 } ?? true
    }

    func reload() throws {
        let file = try ProjectFiles.read(url)
        block.storage.setAttributedString(NSAttributedString(string: file.text))
        block.revision += 1
        encoding = file.encoding
        modified = file.modified
        readOnly = file.readOnly
        isDirty = false
    }

    func moved(to newURL: URL) {
        url = newURL
        block.language = ProjectFiles.language(for: newURL)
        block.revision += 1
    }
}

/// The state of one project window: the folder, the open tabs and the tree (#397).
@MainActor
final class ProjectWorkspace: ObservableObject {
    let root: URL
    @Published private(set) var tabs: [ProjectTab] = []
    @Published var selectedTab: URL?
    @Published var selectedEntry: URL?
    /// Bumped when the tree changed on disk, so folders reload their children.
    @Published private(set) var treeRevision = 0
    @Published var message: String?
    /// A dirty file whose tab is being closed; the window asks what to do.
    @Published var closing: ProjectTab?
    enum SidebarMode: String { case files, search, git }
    @Published var sidebarMode = SidebarMode.files
    private(set) lazy var search = ProjectSearchModel(workspace: self)
    /// The panel below the editor (#399).
    enum Panel: String { case output, problems, terminal }
    @Published var panel: Panel?
    private(set) lazy var runs = ProjectRunModel(root: root)
    private(set) lazy var git = ProjectGitModel(root: root)
    private(set) lazy var languages = ProjectLanguageService(workspace: self)

    static let recentKey = "folio.recentProjects"

    init(root: URL) {
        self.root = root.standardizedFileURL
        Self.remember(self.root)
    }

    var current: ProjectTab? { tabs.first { $0.url == selectedTab } }
    var hasUnsaved: Bool { tabs.contains(where: \.isDirty) }

    // MARK: Tabs

    func open(_ url: URL) {
        if let tab = tabs.first(where: { $0.url == url }) {
            selectedTab = tab.url
            return
        }
        do {
            let tab = ProjectTab(url: url, file: try ProjectFiles.read(url))
            tabs.append(tab)
            selectedTab = url
            languages.opened(tab)
            if tab.readOnly { message = "„\(tab.name)“ ist nur lesbar geöffnet (sehr groß oder schreibgeschützt)." }
        } catch {
            message = "„\(url.lastPathComponent)“: \(error.localizedDescription)"
        }
    }

    /// Closes a tab; a file with unsaved changes asks first unless `force`.
    func close(_ tab: ProjectTab, force: Bool = false) {
        if tab.isDirty, !force {
            closing = tab
            return
        }
        guard let index = tabs.firstIndex(where: { $0 === tab }) else { return }
        tabs.remove(at: index)
        languages.closed(tab)
        if selectedTab == tab.url { selectedTab = tabs.indices.contains(index) ? tabs[index].url : tabs.last?.url }
    }

    func save(_ tab: ProjectTab? = nil) {
        guard let tab = tab ?? current else { return }
        do {
            try tab.save()
            git.refresh()
            languages.saved(tab)
        } catch {
            message = "„\(tab.name)“ konnte nicht gesichert werden: \(error.localizedDescription)"
        }
    }

    func saveAll() { for tab in tabs where tab.isDirty { save(tab) } }

    /// When the window becomes active: unchanged tabs follow edits from outside, files that vanished are reported.
    func checkOutsideChanges() {
        for tab in tabs {
            guard FileManager.default.fileExists(atPath: tab.url.path) else {
                if !tab.isDirty { close(tab) } else { message = "„\(tab.name)“ wurde außerhalb von Folio gelöscht. Sichern legt sie neu an." }
                continue
            }
            guard tab.changedOutside else { continue }
            if tab.isDirty {
                message = "„\(tab.name)“ wurde außerhalb geändert. Deine Änderungen bleiben offen; Sichern überschreibt die Datei."
            } else {
                try? tab.reload()
                languages.changed(tab)
            }
        }
        treeRevision += 1
        git.refresh()
    }

    // MARK: Code actions (#401)

    /// The cursor of the tab in front, as a UTF-16 offset.
    private var cursor: (tab: ProjectTab, offset: Int)? {
        guard let tab = current, let tv = FormattingController.shared.codeView(for: tab.block.id) else { return nil }
        return (tab, tv.selectedRange().location)
    }

    /// The word under the cursor, proposed when renaming.
    var symbolAtCursor: String? {
        guard let (tab, offset) = cursor else { return nil }
        let text = tab.text as NSString
        var start = offset, end = offset
        let word = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_$"))
        func isWord(_ i: Int) -> Bool { UnicodeScalar(text.character(at: i)).map(word.contains) ?? false }
        while start > 0, isWord(start - 1) { start -= 1 }
        while end < text.length, isWord(end) { end += 1 }
        return end > start ? text.substring(with: NSRange(location: start, length: end - start)) : nil
    }

    /// Set by „Symbol umbenennen …“: the window asks for the new name.
    @Published var renamingSymbol: String?

    func goToDefinition() {
        guard let (tab, offset) = cursor else { return }
        Task { await languages.goToDefinition(tab, offset: offset) }
    }

    func showSymbolInfo() {
        guard let (tab, offset) = cursor else { return }
        Task { message = await languages.hover(tab, offset: offset) ?? "Keine Information zu dieser Stelle." }
    }

    func renameSymbol(to newName: String) {
        let clean = newName.trimmingCharacters(in: .whitespaces)
        guard let (tab, offset) = cursor, !clean.isEmpty else { return }
        Task { await languages.rename(tab, offset: offset, to: clean) }
    }

    /// Files changed on disk by an action (rename across files): folders reload their children.
    func treeChanged() { treeRevision += 1 }

    // MARK: Jumping to places

    /// Opens a file and selects a range (search hits) once its editor exists.
    func reveal(_ file: URL, range: NSRange) {
        open(file)
        guard let tab = tabs.first(where: { $0.url == file }) else { return }
        select(range, in: tab, attempts: 10)
    }

    /// Opens a file at a 1-based line and column (build errors).
    func reveal(_ file: URL, line: Int, column: Int? = nil) {
        open(file)
        guard let tab = tabs.first(where: { $0.url == file }) else { return }
        let text = tab.text as NSString
        var location = 0
        for _ in 1..<max(line, 1) {
            let next = text.range(of: "\n", range: NSRange(location: location, length: text.length - location))
            guard next.location != NSNotFound else { break }
            location = NSMaxRange(next)
        }
        let lineRange = text.lineRange(for: NSRange(location: min(location, text.length), length: 0))
        let offset = min(max((column ?? 1) - 1, 0), max(lineRange.length - 1, 0))
        select(NSRange(location: lineRange.location + offset, length: 0), in: tab, attempts: 10)
    }

    private func select(_ range: NSRange, in tab: ProjectTab, attempts: Int) {
        guard let tv = FormattingController.shared.codeView(for: tab.block.id), tv.window != nil else {
            if attempts > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.select(range, in: tab, attempts: attempts - 1) }
            }
            return
        }
        guard NSMaxRange(range) <= (tv.string as NSString).length else { return }
        tv.window?.makeFirstResponder(tv)
        tv.setSelectedRange(range)
        tv.scrollRangeToVisible(range)
        if range.length > 0 { tv.showFindIndicator(for: range) }
    }

    // MARK: Tree actions

    private func checkInside(_ url: URL) -> Bool {
        guard ProjectFiles.isInside(url, root: root) else {
            message = "Das liegt außerhalb des Projekts."
            return false
        }
        return true
    }

    /// The folder new items go into: the selected folder, the folder of the selected file, or the root.
    var targetFolder: URL {
        guard let entry = selectedEntry else { return root }
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: entry.path, isDirectory: &isDir)
        return isDir.boolValue ? entry : entry.deletingLastPathComponent()
    }

    @discardableResult
    func newFile(in folder: URL? = nil, name: String = "Neue Datei.txt") -> URL? {
        let url = ProjectFiles.freeURL(in: folder ?? targetFolder, name: name)
        guard checkInside(url) else { return nil }
        guard FileManager.default.createFile(atPath: url.path, contents: Data()) else {
            message = "Die Datei konnte nicht angelegt werden."
            return nil
        }
        treeRevision += 1
        selectedEntry = url
        open(url)
        return url
    }

    @discardableResult
    func newFolder(in folder: URL? = nil, name: String = "Neuer Ordner") -> URL? {
        let url = ProjectFiles.freeURL(in: folder ?? targetFolder, name: name)
        guard checkInside(url) else { return nil }
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        } catch {
            message = "Der Ordner konnte nicht angelegt werden: \(error.localizedDescription)"
            return nil
        }
        treeRevision += 1
        selectedEntry = url
        return url
    }

    @discardableResult
    func rename(_ url: URL, to name: String) -> URL? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("/"), clean != ".", clean != ".." else {
            message = "Dieser Name geht nicht."
            return nil
        }
        let target = url.deletingLastPathComponent().appendingPathComponent(clean)
        guard target != url else { return url }
        guard checkInside(url), checkInside(target) else { return nil }
        guard !FileManager.default.fileExists(atPath: target.path) else {
            message = "„\(clean)“ gibt es dort schon."
            return nil
        }
        do {
            try FileManager.default.moveItem(at: url, to: target)
        } catch {
            message = "Umbenennen ging nicht: \(error.localizedDescription)"
            return nil
        }
        retarget(from: url, to: target)
        treeRevision += 1
        selectedEntry = target
        return target
    }

    /// Moves to the Trash (never deletes for good); open tabs inside it close, unsaved ones ask first.
    func trash(_ url: URL) {
        guard checkInside(url), url.standardizedFileURL != root else { return }
        let inside = tabs.filter { $0.url == url || $0.url.path.hasPrefix(url.path + "/") }
        if inside.contains(where: \.isDirty) {
            message = "Erst die offenen Änderungen in „\(url.lastPathComponent)“ sichern oder verwerfen."
            return
        }
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        } catch {
            message = "In den Papierkorb legen ging nicht: \(error.localizedDescription)"
            return
        }
        for tab in inside { close(tab, force: true) }
        if selectedEntry == url { selectedEntry = nil }
        treeRevision += 1
    }

    /// Open tabs follow a renamed file or folder.
    private func retarget(from old: URL, to new: URL) {
        for tab in tabs {
            let before = tab.url
            if before == old {
                tab.moved(to: new)
                languages.moved(tab, from: before)
            } else if before.path.hasPrefix(old.path + "/") {
                tab.moved(to: URL(fileURLWithPath: new.path + before.path.dropFirst(old.path.count)))
                languages.moved(tab, from: before)
            } else {
                continue
            }
            if selectedTab == before { selectedTab = tab.url }
        }
    }

    // MARK: Recent projects

    static var recent: [URL] {
        (UserDefaults.standard.stringArray(forKey: recentKey) ?? []).map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    static func remember(_ url: URL) {
        var list = UserDefaults.standard.stringArray(forKey: recentKey) ?? []
        list.removeAll { $0 == url.path }
        list.insert(url.path, at: 0)
        UserDefaults.standard.set(Array(list.prefix(10)), forKey: recentKey)
    }

    /// „Projekt öffnen …“: a folder picker.
    static func chooseFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Öffnen"
        panel.message = "Ordner als Projekt öffnen"
        return panel.runModal() == .OK ? panel.url : nil
    }
}
