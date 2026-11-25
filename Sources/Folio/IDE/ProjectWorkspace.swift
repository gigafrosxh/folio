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
    enum SidebarMode: String { case files, search }
    @Published var sidebarMode = SidebarMode.files
    private(set) lazy var search = ProjectSearchModel(workspace: self)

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
        if selectedTab == tab.url { selectedTab = tabs.indices.contains(index) ? tabs[index].url : tabs.last?.url }
    }

    func save(_ tab: ProjectTab? = nil) {
        guard let tab = tab ?? current else { return }
        do {
            try tab.save()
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
            }
        }
        treeRevision += 1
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
            } else if before.path.hasPrefix(old.path + "/") {
                tab.moved(to: URL(fileURLWithPath: new.path + before.path.dropFirst(old.path.count)))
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
