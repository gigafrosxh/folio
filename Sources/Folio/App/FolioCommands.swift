import AppKit
import SwiftUI
import FolioCore

struct FolioCommands: Commands {
    @ObservedObject var store: NoteStore

    static func docs(_ path: String) -> URL {
        URL(string: "https://github.com/gigafrosxh/folio/blob/main/\(path)")!
    }
    @Environment(\.openWindow) private var openWindow
    /// The project window in front, if any (#397): ⌘S saves its file instead of the note.
    @FocusedObject private var project: ProjectWorkspace?
    private var f: FormattingController { .shared }

    private func fold(_ collapse: Bool) {
        guard let doc = store.currentDocument, let s = doc.headingAtCursor(), !s.content.isEmpty else {
            NSSound.beep()
            return
        }
        if doc.collapsedHeadings.contains(s.heading) != collapse { doc.toggleFold(s.heading) }
    }

    /// „Projekt öffnen …“ and the recent projects (#397).
    @ViewBuilder private var projectItems: some View {
        Button("Projekt öffnen …") { if let url = ProjectWorkspace.chooseFolder() { openWindow(id: "project", value: url) } }
            .keyboardShortcut("o", modifiers: [.command, .shift])
        Menu("Zuletzt geöffnete Projekte") {
            ForEach(ProjectWorkspace.recent, id: \.self) { url in
                Button(url.lastPathComponent) { openWindow(id: "project", value: url) }
            }
        }
    }

    /// „Code“: language server actions in a project window (#401).
    @ViewBuilder private var codeItems: some View {
        Group {
            Button("Gehe zu Definition") { project?.goToDefinition() }
                .keyboardShortcut("j", modifiers: [.command, .control])
            Button("Symbol-Info") { project?.showSymbolInfo() }
                .keyboardShortcut("i", modifiers: [.command, .control])
            Button("Symbol umbenennen …") { project?.renamingSymbol = project?.symbolAtCursor ?? "" }
                .keyboardShortcut("e", modifiers: [.command, .control])
        }
        .disabled(project == nil)
    }

    private var searchTitle: String { project == nil ? "Notizen durchsuchen" : "Im Projekt suchen" }

    /// ⌥⌘F: the project search in a project window, otherwise the note search.
    private func focusSearch() {
        if let project { project.sidebarMode = .search } else { NotificationCenter.default.post(name: .folioFocusSearch, object: nil) }
    }

    /// ⌘F in a project window opens the editor's find bar; elsewhere the note's search.
    private func find(replace: Bool) {
        guard project != nil else { return NotificationCenter.default.post(name: .folioFind, object: replace) }
        let item = NSMenuItem()
        item.tag = Int((replace ? NSTextFinder.Action.showReplaceInterface : .showFindInterface).rawValue)
        NSApp.sendAction(#selector(NSResponder.performTextFinderAction(_:)), to: nil, from: item)
    }

    /// ⌘S: the file of the project window in front, otherwise the note.
    private func save() {
        if let project {
            project.save()
        } else {
            store.currentDocument?.markDirty()
            store.currentDocument?.saveNow()
        }
    }

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Nach Updates suchen …") { NotificationCenter.default.post(name: .folioShowUpdates, object: nil) }
        }
        CommandGroup(replacing: .newItem) {
            Button("Neue Notiz") { store.createNote() }
                .keyboardShortcut("n")
            Button("Neuer Ordner…") { NotificationCenter.default.post(name: .folioNewFolder, object: nil) }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Schnellerfassung …") { QuickCaptureController.shared.show() }
            Button("Tagesnotiz") { store.openDailyNote() }
                .keyboardShortcut("d", modifiers: [.command, .control])
            Button("Neuer Tab") { store.createNoteInNewTab() }
                .keyboardShortcut("t")
            Divider()
            projectItems
            Divider()
            Button("In neuem Fenster öffnen") { if let id = store.currentDocument?.id { openWindow(id: "note", value: id) } }
                .keyboardShortcut("o", modifiers: [.command, .option])
            Button(store.splitNoteID == nil ? "Rechts daneben öffnen" : "Teilung schließen") {
                if store.splitNoteID != nil { store.splitNoteID = nil } else if let id = store.selectedNoteID { store.openInSplit(id) }
            }
            .keyboardShortcut("\\", modifiers: [.command, .option])
            // ⌘W itself closes the tab while several are open (ShortcutCenter, #107); the menu's ⌘W item stays „Schließen“.
            Button("Tab schließen (⌘W)") { if let id = store.selectedNoteID { store.closeTab(id) } }
            Button("Nächster Tab") { store.selectTab(offset: 1) }
                .keyboardShortcut("]", modifiers: [.command, .shift])
            Button("Vorheriger Tab") { store.selectTab(offset: -1) }
                .keyboardShortcut("[", modifiers: [.command, .shift])
            Divider()
            Button("Notiz duplizieren") { if let id = store.currentDocument?.id { store.duplicate(id) } }
                .keyboardShortcut("d")
            // Also reachable from the editor, not only with ⌫ in the note list (#108). No ⌘⌫: in text it deletes the line.
            Button("Notiz in den Papierkorb legen") { if let id = store.currentDocument?.id { store.delete(id) } }
            Divider()
            Button("Apple Notizen importieren…") { NotificationCenter.default.post(name: .folioShowImport, object: nil) }
        }
        // Language server actions in project windows (#401).
        CommandMenu("Code") { codeItems }
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("In Notiz suchen …") { find(replace: false) }
                .keyboardShortcut("f")
            Button("Suchen und ersetzen …") { find(replace: true) }
                .keyboardShortcut("f", modifiers: [.command, .control])
            Button("Weitersuchen") { NotificationCenter.default.post(name: .folioFindNext, object: 1) }
                .keyboardShortcut("g")
            Button("Rückwärts suchen") { NotificationCenter.default.post(name: .folioFindNext, object: -1) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
        }
        // Help with content instead of macOS' „Hilfe ist nicht verfügbar“ (#106).
        CommandGroup(replacing: .help) {
            Button("Folio-Hilfe") { NSWorkspace.shared.open(Self.docs("README.md")) }
                .keyboardShortcut("?", modifiers: .command)
            Button("Tastenkürzel …") {
                UserDefaults.standard.set("shortcuts", forKey: "folio.settingsTab")
                // Through the app menu's „Einstellungen …“ item, which also works when no window is key.
                if let appMenu = NSApp.mainMenu?.items.first?.submenu,
                    let i = appMenu.items.firstIndex(where: { $0.keyEquivalent == "," })
                {
                    appMenu.performActionForItem(at: i)
                }
            }
            Button("Datenschutz und Sicherheit") { NSWorkspace.shared.open(Self.docs("docs/PRIVACY.md")) }
            Button("Änderungen in dieser Version") { NSWorkspace.shared.open(Self.docs("CHANGELOG.md")) }
            Divider()
            Button("Fehler melden oder Idee vorschlagen …") { NSWorkspace.shared.open(SettingsView.issuesURL) }
        }
        CommandGroup(after: .sidebar) {
            Button("Seitenleiste ein-/ausblenden") { NotificationCenter.default.post(name: .folioToggleSidebar, object: nil) }
                .keyboardShortcut("s", modifiers: [.command, .option])
            Button(searchTitle, action: focusSearch)
                .keyboardShortcut("f", modifiers: [.command, .option])
            Button("Fokusmodus") { NotificationCenter.default.post(name: .folioToggleFocus, object: nil) }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Button("Graph") { openWindow(id: "graph") }
                .keyboardShortcut("g", modifiers: [.command, .control])
            Button("Terminal ein-/ausblenden") { NotificationCenter.default.post(name: .folioToggleTerminal, object: nil) }
                .keyboardShortcut("`", modifiers: [.control])
            Button("Ausführungsumgebung der Notiz …") { NotificationCenter.default.post(name: .folioRunEnvironment, object: nil) }
            Divider()
            // Folding headings (#205): the heading the cursor is in, or all of them.
            Button("Abschnitt einklappen") { fold(true) }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Button("Abschnitt ausklappen") { fold(false) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            Button("Alle Abschnitte einklappen") { store.currentDocument?.foldAll(true) }
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option, .control])
            Button("Alle Abschnitte ausklappen") { store.currentDocument?.foldAll(false) }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option, .control])
        }
        // After "New": a .saveItem group disappears once the app has a second scene (note windows).
        CommandGroup(after: .newItem) {
            Button("Sichern", action: save).keyboardShortcut("s")
            Button("Schnell öffnen …") { NotificationCenter.default.post(name: .folioQuickOpen, object: QuickOpenMode.open) }
                .keyboardShortcut("p")
            Menu("Zuletzt geöffnet") {
                let store = NoteStore.shared
                ForEach(store.recent.ids.prefix(15).compactMap { id in store.notes.first { $0.id == id } }, id: \.id) { ref in
                    Button(ref.meta.title.isEmpty ? "Ohne Titel" : ref.meta.title) { store.open(noteID: ref.id) }
                }
            }
            Menu("Neu aus Vorlage") {
                let store = NoteStore.shared
                ForEach(store.templates, id: \.id) { t in
                    Button(t.meta.title) { store.createNote(from: t) }
                }
                Divider()
                Button("Vorlagen verwalten …") {
                    store.ensureStarterTemplates()
                    store.sidebarSelection = .templates
                }
            }
            Button("Als Vorlage sichern") {
                if let doc = NoteStore.shared.currentDocument { NoteStore.shared.saveAsTemplate(doc) }
            }
            Divider()
            Button("Markdown importieren …") { MarkdownTransfer.importWithPanel() }
            Button("Obsidian-Vault importieren …") { ObsidianImporter.importWithPanel() }
            Button("PDF importieren …") { PDFImport.importWithPanel() }
            Button("Als Markdown exportieren …") {
                if let doc = NoteStore.shared.currentDocument { MarkdownTransfer.exportWithPanel(doc) }
            }
            .keyboardShortcut("e", modifiers: [.command, .option])
            Divider()
            Button("Versionsverlauf …") { NotificationCenter.default.post(name: .folioShowHistory, object: nil) }
                .keyboardShortcut("y", modifiers: [.command, .option])
            Button("Als PDF exportieren …") { NotificationCenter.default.post(name: .folioInsert, object: "exportpdf") }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Button("Informationen zur Notiz") { NotePrinter.showInfoForCurrentNote() }
        }
        // ⌘P stays „Schnell öffnen“ (#73), so printing has no shortcut of its own (#169).
        CommandGroup(replacing: .printItem) {
            Button("Drucken …") { NotePrinter.printCurrentNote() }
        }
        CommandMenu("Format") {
            ForEach(TextStyle.allCases) { style in
                if let key = style.shortcut {
                    Button(style.label) { f.apply(style) }.keyboardShortcut(KeyEquivalent(key), modifiers: [.command, .shift])
                } else {
                    Button(style.label) { f.apply(style) }
                }
            }
            Divider()
            Button("Fett") { f.toggleBold() }.keyboardShortcut("b")
            Button("Kursiv") { f.toggleItalic() }.keyboardShortcut("i")
            Button("Unterstrichen") { f.toggleUnderline() }.keyboardShortcut("u")
            Button("Durchgestrichen") { f.toggleStrikethrough() }.keyboardShortcut("x", modifiers: [.command, .shift])
            Divider()
            Button("Checkliste") { f.toggleList(.checklist) }.keyboardShortcut("l", modifiers: [.command, .shift])
            Button("Aufzählung") { f.toggleList(.bullet) }.keyboardShortcut("7", modifiers: [.command, .shift])
            Button("Nummerierte Liste") { f.toggleList(.numbered) }.keyboardShortcut("8", modifiers: [.command, .shift])
            Button("Einrücken") { f.indent(1) }.keyboardShortcut("]")
            Button("Ausrücken") { f.indent(-1) }.keyboardShortcut("[")
            Divider()
            Button("Link…") { NotificationCenter.default.post(name: .folioInsert, object: "link") }.keyboardShortcut("k")
            Button("Link zu Notiz …") { NotificationCenter.default.post(name: .folioQuickOpen, object: QuickOpenMode.link) }
                .keyboardShortcut("k", modifiers: [.command, .option])
            Button("Writing Tools …") { f.showWritingTools() }.keyboardShortcut("w", modifiers: [.command, .shift])
            Button("KI-Chat") { NotificationCenter.default.post(name: .folioToggleChat, object: nil) }
                .keyboardShortcut("i", modifiers: [.command, .option])
            Button("Bibliothek fragen …") { NotificationCenter.default.post(name: .folioAskLibrary, object: nil) }
                .keyboardShortcut("i", modifiers: [.command, .option, .shift])
            Button("Schrift größer") { f.changeFontSize(by: 2) }.keyboardShortcut("+")
            Button("Schrift kleiner") { f.changeFontSize(by: -2) }.keyboardShortcut("-")
        }
        CommandMenu("Einfügen") {
            Button("Code-Block") { NotificationCenter.default.post(name: .folioInsert, object: "code") }
                .keyboardShortcut("c", modifiers: [.command, .option])
            Button("Numbers-Tabelle") { NotificationCenter.default.post(name: .folioInsert, object: "numbers") }
                .keyboardShortcut("t", modifiers: [.command, .option])
            Button("Datei, PDF oder Bild…") { NotificationCenter.default.post(name: .folioInsert, object: "file") }
                .keyboardShortcut("a", modifiers: [.command, .shift])
            Button("Datenbank-Abfrage") { NotificationCenter.default.post(name: .folioInsert, object: "database") }
            Button("Formel (LaTeX)") { NotificationCenter.default.post(name: .folioInsert, object: "math") }
                .keyboardShortcut("m", modifiers: [.command, .option])
            Button("Diagramm (Mermaid)") { NotificationCenter.default.post(name: .folioInsert, object: "diagram") }
                .keyboardShortcut("g", modifiers: [.command, .option])
            Button("Notiz einbetten …") { NotificationCenter.default.post(name: .folioQuickOpen, object: QuickOpenMode.embed) }
            Button("Audioaufnahme") { NotificationCenter.default.post(name: .folioInsert, object: "audio") }
                .keyboardShortcut("r", modifiers: [.command, .option])
            Button("Zeichnung") { NotificationCenter.default.post(name: .folioInsert, object: "drawing") }
                .keyboardShortcut("d", modifiers: [.command, .option])
            Button("Skizze/Foto vom iPhone oder iPad…") { NotificationCenter.default.post(name: .folioInsert, object: "device") }
                .keyboardShortcut("d", modifiers: [.command, .option, .shift])
            // ⌥⌘W belongs to macOS ("Alle schließen").
            Button("Webseite…") { NotificationCenter.default.post(name: .folioInsert, object: "web") }
                .keyboardShortcut("l", modifiers: [.command, .option])
            Button("Bild mit Image Playground…") { NotificationCenter.default.post(name: .folioInsert, object: "playground") }
                .keyboardShortcut("p", modifiers: [.command, .option])
        }
    }
}
