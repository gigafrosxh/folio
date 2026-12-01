import AppKit
import Combine
import FolioCore

/// Language servers of one project window (#401): one per language, started when its first file opens.
@MainActor
final class ProjectLanguageService: ObservableObject {
    /// Errors and warnings per file, as the servers last reported them.
    @Published private(set) var diagnostics: [URL: [ProjectLanguageServer.Diagnostic]] = [:]
    private var servers: [String: ProjectLanguageServer] = [:]
    private var reportedMissing: Set<String> = []
    private var pendingChanges: [URL: Task<Void, Never>] = [:]
    private unowned let workspace: ProjectWorkspace

    init(workspace: ProjectWorkspace) { self.workspace = workspace }

    /// Problems for the panel: every file's diagnostics, errors first.
    var problems: [ProblemLocation] {
        diagnostics.flatMap { file, list in
            list.map { ProblemLocation(file: file, line: $0.line + 1, column: $0.character + 1, message: $0.message, isWarning: !$0.isError) }
        }
        .sorted { ($0.isWarning ? 1 : 0, $0.file.path, $0.line) < ($1.isWarning ? 1 : 0, $1.file.path, $1.line) }
    }

    private func server(for tab: ProjectTab) -> ProjectLanguageServer? {
        let language = tab.block.language
        if let server = servers[language], server.isAlive { return server }
        guard ProjectLanguageServer.isSupported(language) else { return nil }
        guard let server = ProjectLanguageServer(language: language, root: workspace.root) else {
            if reportedMissing.insert(language).inserted {
                let name = Languages.spec(for: language).name
                let hint = ProjectLanguageServer.installHints[language].map { " Installieren: \($0)" } ?? ""
                workspace.message = "Für \(name) ist kein Language Server installiert, daher ohne Diagnosen und Gehe zu Definition.\(hint)"
            }
            return nil
        }
        server.onDiagnostics = { [weak self] file, list in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.received(list, for: file) } }
        }
        servers[language] = server
        return server
    }

    private func received(_ list: [ProjectLanguageServer.Diagnostic], for file: URL) {
        // Servers may answer with the resolved path (/private/var for /var): match by the path inside the project.
        let relative = ProjectFiles.relativePath(file, root: workspace.root)
        let key = workspace.tabs.first { ProjectFiles.relativePath($0.url, root: workspace.root) == relative }?.url ?? file
        diagnostics[key] = list.isEmpty ? nil : list
        guard let tab = workspace.tabs.first(where: { $0.url == key }) else { return }
        tab.block.diagnostics = list.map {
            CodeDiagnostic(line: $0.line + 1, column: $0.character + 1, message: $0.message, severity: $0.isError ? .error : .warning)
        }
    }

    // MARK: Documents

    func opened(_ tab: ProjectTab) { server(for: tab)?.open(tab.url, text: tab.text) }

    /// Sends the new text a moment after typing stops.
    func changed(_ tab: ProjectTab) {
        guard let server = servers[tab.block.language] else { return }
        pendingChanges[tab.url]?.cancel()
        pendingChanges[tab.url] = Task { [weak tab] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let tab else { return }
            server.change(tab.url, text: tab.text)
        }
    }

    /// Before a request, the server must have the text as it is now.
    private func flush(_ tab: ProjectTab, _ server: ProjectLanguageServer) {
        if let pending = pendingChanges.removeValue(forKey: tab.url) {
            pending.cancel()
            server.change(tab.url, text: tab.text)
        }
    }

    func saved(_ tab: ProjectTab) { servers[tab.block.language]?.save(tab.url) }

    func closed(_ tab: ProjectTab) {
        servers[tab.block.language]?.close(tab.url)
        diagnostics[tab.url] = nil
    }

    /// A renamed file is closed under its old name and opened under the new one.
    func moved(_ tab: ProjectTab, from old: URL) {
        servers[tab.block.language]?.close(old)
        diagnostics[old] = nil
        opened(tab)
    }

    func shutdown() {
        for server in servers.values { server.shutdown() }
        servers.removeAll()
    }

    // MARK: Requests

    private func position(in tab: ProjectTab, offset: Int) -> ProjectLanguageServer.Position {
        ProjectLanguageServer.position(of: offset, in: tab.text as NSString)
    }

    /// Completions for the editor, or nil when no server handles the file (the editor then uses its own).
    func completions(_ tab: ProjectTab, offset: Int) async -> [CompletionItem]? {
        guard let server = servers[tab.block.language], server.isAlive else { return nil }
        flush(tab, server)
        return await server.completion(tab.url, at: position(in: tab, offset: offset))
    }

    func goToDefinition(_ tab: ProjectTab, offset: Int) async {
        guard let server = server(for: tab) else { return }
        flush(tab, server)
        guard let target = await server.definition(tab.url, at: position(in: tab, offset: offset)).first else {
            workspace.message = "Keine Definition gefunden."
            return
        }
        guard ProjectFiles.isInside(target.file, root: workspace.root) else {
            workspace.message = "Die Definition liegt außerhalb des Projekts: \(target.file.path)"
            return
        }
        let file = workspace.root.appendingPathComponent(ProjectFiles.relativePath(target.file, root: workspace.root))
        workspace.reveal(file, line: target.position.line + 1, column: target.position.character + 1)
    }

    func hover(_ tab: ProjectTab, offset: Int) async -> String? {
        guard let server = server(for: tab) else { return nil }
        flush(tab, server)
        return await server.hover(tab.url, at: position(in: tab, offset: offset))
    }

    /// Renames the symbol at `offset` everywhere the server knows it; open tabs change in the editor
    /// (saved with ⌘S), closed files inside the project are written. Returns the number of files.
    @discardableResult
    func rename(_ tab: ProjectTab, offset: Int, to newName: String) async -> Int {
        guard let server = server(for: tab) else { return 0 }
        flush(tab, server)
        let edits = await server.rename(tab.url, at: position(in: tab, offset: offset), to: newName)
        var files = 0
        for (url, list) in edits where ProjectFiles.isInside(url, root: workspace.root) {
            let local = workspace.root.appendingPathComponent(ProjectFiles.relativePath(url, root: workspace.root))
            if let open = workspace.tabs.first(where: { $0.url == local }) {
                guard !open.readOnly else { continue }
                open.replaceAll(with: ProjectLanguageServer.apply(list, to: open.text))
                changed(open)
            } else if let read = try? ProjectFiles.read(local), !read.readOnly {
                guard (try? ProjectFiles.write(ProjectLanguageServer.apply(list, to: read.text), to: local, encoding: read.encoding)) != nil else { continue }
            } else {
                continue
            }
            files += 1
        }
        workspace.message = files == 0 ? "Umbenennen war hier nicht möglich." : "„\(newName)“ in \(files) \(files == 1 ? "Datei" : "Dateien") umbenannt."
        workspace.treeChanged()
        return files
    }
}
