import AppKit
import SwiftUI
import FolioCore

/// The IDE window (#397): file tree on the left, tabs and the editor on the right.
/// An extra feature: without an unlock key (#395) the window explains where to unlock it.
struct ProjectWindowView: View {
    let root: URL
    @ObservedObject private var access = ProAccess.shared

    var body: some View {
        Group {
            if access.isUnlocked {
                ProjectWorkspaceView(root: root)
            } else {
                ProLockedView(feature: "Die IDE")
            }
        }
        .frame(minWidth: 760, minHeight: 480)
        .navigationTitle(root.lastPathComponent)
    }
}

/// Shown instead of an extra feature while Folio is not unlocked.
struct ProLockedView: View {
    let feature: String
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        ContentUnavailableView {
            Label("\(feature) ist eine Zusatzfunktion", systemImage: "key")
        } description: {
            Text("Sie braucht einen persönlichen Freischalt-Key. Den gibst du unter Einstellungen › Zusatzfunktionen ein.")
        } actions: {
            Button("Einstellungen öffnen") {
                UserDefaults.standard.set("unlock", forKey: "folio.settingsTab")
                openSettings()
            }
        }
    }
}

struct ProjectWorkspaceView: View {
    @StateObject private var workspace: ProjectWorkspace

    init(root: URL) { _workspace = StateObject(wrappedValue: ProjectWorkspace(root: root)) }

    var body: some View { ProjectWorkspaceContent(workspace: workspace) }
}

struct ProjectWorkspaceContent: View {
    @ObservedObject var workspace: ProjectWorkspace

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .focusedSceneObject(workspace)
        .onAppear { workspace.git.refresh() }
        // Closing the window ends what it started: the running configuration and the project terminal.
        .onDisappear {
            workspace.runs.stop()
            workspace.languages.shutdown()
            TerminalSession.closeProject(workspace.root)
        }
        .alert(
            "Symbol umbenennen", isPresented: Binding(get: { workspace.renamingSymbol != nil }, set: { if !$0 { workspace.renamingSymbol = nil } })
        ) {
            TextField("Neuer Name", text: Binding(get: { workspace.renamingSymbol ?? "" }, set: { workspace.renamingSymbol = $0 }))
            Button("Umbenennen") {
                if let name = workspace.renamingSymbol { workspace.renameSymbol(to: name) }
                workspace.renamingSymbol = nil
            }
            Button("Abbrechen", role: .cancel) { workspace.renamingSymbol = nil }
        } message: {
            Text("Der Language Server ändert alle Stellen im Projekt. Offene Dateien sicherst du danach mit ⌘S.")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            workspace.checkOutsideChanges()
        }
        .alert(
            "Änderungen sichern?", isPresented: Binding(get: { workspace.closing != nil }, set: { if !$0 { workspace.closing = nil } }),
            presenting: workspace.closing
        ) { tab in
            Button("Sichern") {
                workspace.save(tab)
                if !tab.isDirty { workspace.close(tab) }
            }
            Button("Nicht sichern", role: .destructive) { workspace.close(tab, force: true) }
            Button("Abbrechen", role: .cancel) {}
        } message: { tab in
            Text("„\(tab.name)“ hat Änderungen, die noch nicht gesichert sind.")
        }
        .overlay(alignment: .bottom) {
            if let message = workspace.message {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                    Text(message).lineLimit(8).textSelection(.enabled)
                    Button("OK") { workspace.message = nil }.buttonStyle(.borderless)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                .padding(12)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

extension ProjectWorkspaceContent {
    /// Files or search, switched at the top (#397, #398).
    var sidebar: some View {
        VStack(spacing: 0) {
            Picker("Seitenleiste", selection: $workspace.sidebarMode) {
                Label("Dateien", systemImage: "folder").tag(ProjectWorkspace.SidebarMode.files)
                Label("Suchen", systemImage: "magnifyingglass").tag(ProjectWorkspace.SidebarMode.search)
                Label("Git", systemImage: "arrow.triangle.branch").tag(ProjectWorkspace.SidebarMode.git)
            }
            .pickerStyle(.segmented).labelsHidden()
            .padding(.horizontal, 10).padding(.vertical, 6)
            switch workspace.sidebarMode {
            case .files: ProjectTreeView(workspace: workspace)
            case .search: ProjectSearchView(model: workspace.search, root: workspace.root)
            case .git: ProjectGitView(git: workspace.git)
            }
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 260, max: 460)
    }

    /// Tabs, the editor and the panel below it (#399).
    var detail: some View {
        VStack(spacing: 0) {
            ProjectTabBar(workspace: workspace)
            Divider()
            VSplitView {
                Group {
                    if let tab = workspace.current {
                        ProjectEditor(tab: tab, workspace: workspace).id(tab.url)
                    } else {
                        ContentUnavailableView("Keine Datei geöffnet", systemImage: "doc.text", description: Text("Wähle links eine Datei aus."))
                    }
                }
                .frame(minHeight: 200)
                if workspace.panel != nil {
                    ProjectBottomPanel(workspace: workspace, runs: workspace.runs, languages: workspace.languages)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) { ProjectRunToolbar(runs: workspace.runs, workspace: workspace) }
        }
    }
}

// MARK: Tree

struct ProjectTreeView: View {
    @ObservedObject var workspace: ProjectWorkspace
    @State private var renaming: URL?
    @State private var newName = ""

    var body: some View {
        List(selection: $workspace.selectedEntry) {
            ProjectFolderRows(folder: workspace.root, workspace: workspace, renaming: $renaming, newName: $newName)
        }
        .listStyle(.sidebar)
        .contextMenu { folderMenu(workspace.root) }
        .onChange(of: workspace.selectedEntry) { _, url in
            guard let url, !isFolder(url) else { return }
            workspace.open(url)
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    workspace.newFile()
                } label: {
                    Label("Neue Datei", systemImage: "doc.badge.plus")
                }
                Button {
                    workspace.newFolder()
                } label: {
                    Label("Neuer Ordner", systemImage: "folder.badge.plus")
                }
            }
        }
        .alert("Umbenennen", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $newName)
            Button("Umbenennen") {
                if let url = renaming { workspace.rename(url, to: newName) }
                renaming = nil
            }
            Button("Abbrechen", role: .cancel) { renaming = nil }
        }
    }

    @ViewBuilder private func folderMenu(_ folder: URL) -> some View {
        Button("Neue Datei") { workspace.newFile(in: folder) }
        Button("Neuer Ordner") { workspace.newFolder(in: folder) }
        Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
    }

    private func isFolder(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }
}

/// The children of one folder; subfolders load their own children only when expanded.
struct ProjectFolderRows: View {
    let folder: URL
    @ObservedObject var workspace: ProjectWorkspace
    @Binding var renaming: URL?
    @Binding var newName: String

    var body: some View {
        let entries = ProjectFiles.children(of: folder)
        let _ = workspace.treeRevision
        ForEach(entries) { entry in
            if entry.isFolder {
                DisclosureGroup {
                    ProjectFolderRows(folder: entry.url, workspace: workspace, renaming: $renaming, newName: $newName)
                } label: {
                    row(entry, icon: "folder")
                }
                .tag(entry.url)
            } else {
                row(entry, icon: icon(for: entry.url)).tag(entry.url)
            }
        }
    }

    private func row(_ entry: ProjectFiles.Entry, icon: String) -> some View {
        Label {
            HStack(spacing: 4) {
                Text(entry.name).lineLimit(1)
                if let kind = workspace.git.badge(for: entry.url) {
                    Text(kind.rawValue).font(.caption2.monospaced().bold()).foregroundStyle(ProjectGitView.color(kind))
                        .accessibilityLabel("Git: \(kind.rawValue)")
                }
                if workspace.tabs.contains(where: { $0.url == entry.url && $0.isDirty }) {
                    Circle().frame(width: 6, height: 6).foregroundStyle(.secondary).accessibilityLabel("ungesichert")
                }
            }
        } icon: {
            Image(systemName: icon)
        }
        .contextMenu {
            if entry.isFolder {
                Button("Neue Datei") { workspace.newFile(in: entry.url) }
                Button("Neuer Ordner") { workspace.newFolder(in: entry.url) }
                Divider()
            }
            Button("Umbenennen …") {
                newName = entry.name
                renaming = entry.url
            }
            Button("Im Finder zeigen") { NSWorkspace.shared.activateFileViewerSelecting([entry.url]) }
            Divider()
            Button("In den Papierkorb", role: .destructive) { workspace.trash(entry.url) }
        }
    }

    private func icon(for url: URL) -> String {
        switch ProjectFiles.language(for: url) {
        case "plain": return url.pathExtension.lowercased() == "md" ? "doc.richtext" : "doc.text"
        case "markdown": return "doc.richtext"
        case "json", "yaml": return "curlybraces"
        default: return "chevron.left.forwardslash.chevron.right"
        }
    }
}

// MARK: Tabs and editor

struct ProjectTabBar: View {
    @ObservedObject var workspace: ProjectWorkspace

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(workspace.tabs) { tab in
                    ProjectTabButton(tab: tab, workspace: workspace)
                }
            }
            .padding(.horizontal, 6).padding(.vertical, 4)
        }
        .frame(height: 34)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct ProjectTabButton: View {
    @ObservedObject var tab: ProjectTab
    @ObservedObject var workspace: ProjectWorkspace

    var body: some View {
        let selected = workspace.selectedTab == tab.url
        HStack(spacing: 6) {
            Text(tab.name).lineLimit(1)
            if tab.readOnly { Image(systemName: "lock").font(.caption2).accessibilityLabel("nur lesbar") }
            Button {
                workspace.close(tab)
            } label: {
                Image(systemName: tab.isDirty ? "circle.fill" : "xmark").font(.system(size: tab.isDirty ? 7 : 9, weight: .semibold))
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(tab.isDirty ? "\(tab.name) schließen (ungesichert)" : "\(tab.name) schließen")
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(selected ? Color.accentColor.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onTapGesture { workspace.selectedTab = tab.url }
        .help(tab.url.path)
    }
}

struct ProjectEditor: View {
    @ObservedObject var tab: ProjectTab
    @ObservedObject var workspace: ProjectWorkspace
    @EnvironmentObject private var theme: ThemeManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var height: CGFloat = 400

    var body: some View {
        let codeTheme = theme.codeTheme(dark: colorScheme == .dark)
        GeometryReader { geo in
            ScrollView(.vertical) {
                CodeEditorView(
                    block: tab.block, height: $height, codeTheme: codeTheme, font: theme.codeFont(), showLineNumbers: true,
                    onChange: {
                        tab.markChanged()
                        workspace.languages.changed(tab)
                    }, onRun: {}, onFocus: {}, editable: !tab.readOnly,
                    externalCompletions: { [languages = workspace.languages, tab] ctx in
                        await languages.completions(tab, offset: ctx.offset)
                    }
                )
                // Short files start at the top, not in the middle of the window.
                .frame(maxWidth: .infinity, minHeight: max(height, geo.size.height), alignment: .top)
                .onChange(of: tab.block.diagnostics) { DiagnosticMarks.apply(tab.block) }
            }
            .background(Color(nsColor: codeTheme.backgroundColor))
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Text(ProjectFiles.relativePath(tab.url, root: workspace.root)).lineLimit(1).truncationMode(.middle)
                Spacer()
                if !tab.block.diagnostics.isEmpty {
                    let errors = tab.block.diagnostics.filter { $0.severity == .error }.count
                    Label("\(errors)", systemImage: "xmark.octagon.fill").foregroundStyle(errors > 0 ? .red : .secondary)
                    Label("\(tab.block.diagnostics.count - errors)", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                Text(Languages.spec(for: tab.block.language).name)
                if tab.readOnly { Text("· nur lesbar") }
            }
            .font(.caption).foregroundStyle(.secondary)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(.bar)
        }
    }
}
