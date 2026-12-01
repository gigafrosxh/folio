import SwiftUI
import FolioCore

/// Run configuration picker and Run/Stop in the project window's toolbar (#399).
struct ProjectRunToolbar: View {
    @ObservedObject var runs: ProjectRunModel
    @ObservedObject var workspace: ProjectWorkspace
    @State private var editing = false

    var body: some View {
        HStack(spacing: 6) {
            Menu {
                ForEach(runs.available) { config in
                    Button(config.name) { runs.selectedID = config.id }
                }
                if !runs.available.isEmpty { Divider() }
                Button("Konfigurationen bearbeiten …") { editing = true }
            } label: {
                Text(runs.selected?.name ?? "Keine Konfiguration").lineLimit(1)
            }
            .frame(maxWidth: 220)
            .help("Run-Konfiguration")
            if runs.running != nil {
                Button {
                    runs.stop()
                } label: {
                    Label("Stopp", systemImage: "stop.fill")
                }
                .help("Stoppen (⌘.)")
                .keyboardShortcut(".", modifiers: .command)
            } else {
                Button {
                    workspace.saveAll()
                    workspace.panel = .output
                    runs.run()
                } label: {
                    Label("Ausführen", systemImage: "play.fill")
                }
                .help("Sichern und ausführen (⌘R)")
                .keyboardShortcut("r", modifiers: .command)
                .disabled(runs.selected == nil)
            }
            Button {
                workspace.panel = workspace.panel == nil ? .terminal : nil
            } label: {
                Label("Unterer Bereich", systemImage: "rectangle.bottomthird.inset.filled")
            }
            .help("Ausgabe und Terminal ein-/ausblenden")
        }
        .sheet(isPresented: $editing) { RunConfigurationsSheet(runs: runs) }
    }
}

/// Output, problems and the project terminal below the editor.
struct ProjectBottomPanel: View {
    @ObservedObject var workspace: ProjectWorkspace
    @ObservedObject var runs: ProjectRunModel
    @ObservedObject var languages: ProjectLanguageService
    /// The last run's problems and the language servers' diagnostics (#399, #401).
    private var problems: [ProblemLocation] { runs.problems + languages.problems }
    @EnvironmentObject private var theme: ThemeManager
    @State private var input = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("Bereich", selection: Binding(get: { workspace.panel ?? .output }, set: { workspace.panel = $0 })) {
                    Text("Ausgabe").tag(ProjectWorkspace.Panel.output)
                    Text(problems.isEmpty ? "Probleme" : "Probleme (\(problems.count))").tag(ProjectWorkspace.Panel.problems)
                    Text("Terminal").tag(ProjectWorkspace.Panel.terminal)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                Spacer()
                status
                Button {
                    workspace.panel = nil
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless).accessibilityLabel("Bereich schließen")
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            Divider()
            switch workspace.panel ?? .output {
            case .output: outputView
            case .problems: problemsView
            case .terminal:
                TerminalPanel(session: TerminalSession.session(forProject: workspace.root), onClose: { workspace.panel = nil })
            }
        }
        .frame(minHeight: 140, idealHeight: 220)
        .background(Color(nsColor: .textBackgroundColor))
    }

    @ViewBuilder private var status: some View {
        if let running = runs.running {
            HStack(spacing: 4) {
                ProgressView().controlSize(.small)
                Text("\(running.name) läuft").font(.caption)
            }
        } else if let status = runs.exitStatus {
            Label(status == 0 ? "Fertig" : "Status \(status)", systemImage: status == 0 ? "checkmark.circle" : "xmark.octagon")
                .font(.caption).foregroundStyle(status == 0 ? .green : .red)
        }
    }

    private var outputView: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    Text(runs.output.isEmpty ? "Noch keine Ausgabe. ⌘R führt die gewählte Konfiguration aus." : runs.output)
                        .font(.system(size: max(theme.codeFont().pointSize - 1, 10), design: .monospaced))
                        .foregroundStyle(runs.output.isEmpty ? .secondary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                    Color.clear.frame(height: 1).id("end")
                }
                .onChange(of: runs.output) { _, _ in proxy.scrollTo("end", anchor: .bottom) }
            }
            if runs.running != nil {
                TextField("Eingabe für das Programm (⏎ sendet)", text: $input)
                    .textFieldStyle(.plain).font(.system(.body, design: .monospaced))
                    .padding(6)
                    .onSubmit {
                        runs.send(input)
                        input = ""
                    }
            }
        }
    }

    private var problemsView: some View {
        List(problems, id: \.self) { problem in
            Button {
                workspace.reveal(problem.file, line: problem.line, column: problem.column)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: problem.isWarning ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(problem.isWarning ? .orange : .red)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(problem.message.isEmpty ? "Fehler" : problem.message).lineLimit(2)
                        Text("\(ProjectFiles.relativePath(problem.file, root: workspace.root)):\(problem.line)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .overlay {
            if problems.isEmpty {
                Text("Keine Probleme gefunden.").foregroundStyle(.secondary)
            }
        }
    }
}

/// Editing the saved configurations; saved to `.folio-project.json`.
struct RunConfigurationsSheet: View {
    @ObservedObject var runs: ProjectRunModel
    @Environment(\.dismiss) private var dismiss
    @State private var items: [RunConfiguration] = []
    @State private var selection: UUID?
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Run-Konfigurationen").font(.headline)
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 6) {
                    List(selection: $selection) {
                        ForEach(items) { Text($0.name).tag($0.id) }
                    }
                    .frame(width: 200, height: 240)
                    HStack {
                        Button {
                            add()
                        } label: {
                            Image(systemName: "plus")
                        }.accessibilityLabel("Konfiguration hinzufügen")
                        Button {
                            items.removeAll { $0.id == selection }
                        } label: {
                            Image(systemName: "minus")
                        }
                        .disabled(selection == nil).accessibilityLabel("Konfiguration entfernen")
                        Spacer()
                    }
                }
                if let index = items.firstIndex(where: { $0.id == selection }) {
                    Form {
                        TextField("Name", text: $items[index].name)
                        TextField("Befehl", text: $items[index].command, axis: .vertical).font(.system(.body, design: .monospaced))
                        TextField("Ordner (relativ zum Projekt)", text: $items[index].directory)
                        TextField("Umgebung (NAME=Wert, je Zeile)", text: environment(index), axis: .vertical)
                            .font(.system(.body, design: .monospaced)).lineLimit(3...6)
                    }
                    .frame(width: 380)
                } else {
                    Text("Links eine Konfiguration wählen oder mit + anlegen.").foregroundStyle(.secondary).frame(width: 380, height: 240)
                }
            }
            if let error { Text(error).foregroundStyle(.red).font(.callout) }
            HStack {
                Text("Gespeichert in \(ProjectConfig.fileName) im Projektordner.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }
                Button("Sichern") {
                    do {
                        try runs.save(items.filter { !$0.command.trimmingCharacters(in: .whitespaces).isEmpty })
                        dismiss()
                    } catch {
                        self.error = "Sichern ging nicht: \(error.localizedDescription)"
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .onAppear {
            items = runs.available
            selection = runs.selected?.id
        }
    }

    private func add() {
        let new = RunConfiguration(name: "Neue Konfiguration", command: "")
        items.append(new)
        selection = new.id
    }

    private func environment(_ index: Int) -> Binding<String> {
        Binding(
            get: { items[index].environment.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "\n") },
            set: { text in
                var env: [String: String] = [:]
                for line in text.split(separator: "\n") {
                    let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
                    if parts.count == 2, !parts[0].trimmingCharacters(in: .whitespaces).isEmpty {
                        env[parts[0].trimmingCharacters(in: .whitespaces)] = parts[1]
                    }
                }
                items[index].environment = env
            })
    }
}
