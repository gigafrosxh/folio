import SwiftUI
import FolioCore

/// Git in the project sidebar (#400): branch, changes to stage, commit, pull and push.
struct ProjectGitView: View {
    @ObservedObject var git: ProjectGitModel
    @State private var newBranch = ""
    @State private var naming = false

    var body: some View {
        if git.isRepository {
            VStack(alignment: .leading, spacing: 8) {
                header
                commitBox
                if let error = git.error {
                    Text(error).font(.caption).foregroundStyle(.red).padding(.horizontal, 10).textSelection(.enabled)
                }
                changes
            }
            .padding(.top, 4)
            .sheet(isPresented: diffShown) { diffSheet }
            .alert("Neuer Branch", isPresented: $naming) {
                TextField("Name", text: $newBranch)
                Button("Anlegen") {
                    git.createBranch(newBranch.trimmingCharacters(in: .whitespaces))
                    newBranch = ""
                }
                Button("Abbrechen", role: .cancel) { newBranch = "" }
            }
        } else {
            ContentUnavailableView("Kein Git-Repository", systemImage: "arrow.triangle.branch", description: Text("Dieser Ordner wird nicht mit Git verwaltet."))
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Menu {
                ForEach(git.branches, id: \.self) { branch in
                    Button(branch) { git.switchTo(branch) }.disabled(branch == git.status.branch)
                }
                Divider()
                Button("Neuer Branch …") { naming = true }
            } label: {
                Label(git.status.branch ?? "losgelöst", systemImage: "arrow.triangle.branch").lineLimit(1)
            }
            .fixedSize()
            Spacer()
            if git.status.ahead > 0 || git.status.behind > 0 {
                Text("↑\(git.status.ahead) ↓\(git.status.behind)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityLabel("\(git.status.ahead) voraus, \(git.status.behind) zurück")
            }
            Button {
                git.pull()
            } label: {
                Image(systemName: "arrow.down.circle")
            }.help("Pull (nur vorspulen)").accessibilityLabel("Pull")
            Button {
                git.push()
            } label: {
                Image(systemName: "arrow.up.circle")
            }.help("Push").accessibilityLabel("Push")
            if let busy = git.busy {
                ProgressView().controlSize(.small).help(busy)
            }
        }
        .buttonStyle(.borderless)
        .disabled(git.busy != nil)
        .padding(.horizontal, 10)
    }

    private var commitBox: some View {
        VStack(alignment: .trailing, spacing: 4) {
            TextField("Commit-Nachricht", text: $git.message, axis: .vertical).lineLimit(2...5).textFieldStyle(.roundedBorder)
            Button("Commit (\(git.staged.count))") { git.commit() }
                .disabled(git.staged.isEmpty || git.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || git.busy != nil)
                .keyboardShortcut(.return, modifiers: .command)
        }
        .padding(.horizontal, 10)
    }

    private var changes: some View {
        List {
            if !git.staged.isEmpty {
                Section("Vorgemerkt") {
                    ForEach(git.staged) { row($0, staged: true) }
                }
            }
            Section {
                ForEach(git.unstaged) { row($0, staged: false) }
            } header: {
                HStack {
                    Text("Änderungen")
                    Spacer()
                    if !git.unstaged.isEmpty { Button("Alle vormerken") { git.stageAll() }.buttonStyle(.borderless).font(.caption) }
                }
            }
        }
        .listStyle(.sidebar)
        .overlay { if git.status.changes.isEmpty { Text("Keine Änderungen.").foregroundStyle(.secondary) } }
    }

    private func row(_ change: GitClient.Change, staged: Bool) -> some View {
        let kind = (staged ? change.staged : change.unstaged) ?? .modified
        return HStack(spacing: 6) {
            Text(kind.rawValue).font(.caption.monospaced().bold()).foregroundStyle(ProjectGitView.color(kind)).frame(width: 14)
            Text(change.path).lineLimit(1).truncationMode(.head)
            Spacer()
            Button {
                staged ? git.unstage(change) : git.stage(change)
            } label: {
                Image(systemName: staged ? "minus" : "plus")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(staged ? "\(change.path) zurücknehmen" : "\(change.path) vormerken")
        }
        .contentShape(Rectangle())
        .onTapGesture { git.showDiff(change, staged: staged) }
        .help("Klick zeigt die Änderungen")
    }

    static func color(_ kind: GitClient.Change.Kind) -> Color {
        switch kind {
        case .added, .untracked: return .green
        case .deleted, .conflict: return .red
        case .modified, .renamed: return .orange
        }
    }

    private var diffShown: Binding<Bool> { Binding(get: { git.diff != nil }, set: { if !$0 { git.diff = nil } }) }

    @ViewBuilder private var diffSheet: some View {
        if let diff = git.diff {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(diff.path)\(diff.staged ? " (vorgemerkt)" : "")").font(.headline)
                ScrollView([.vertical, .horizontal]) { DiffText(text: diff.text).padding(6) }
                    .background(Color(nsColor: .textBackgroundColor))
                HStack {
                    Spacer()
                    Button("Schließen") { git.diff = nil }.keyboardShortcut(.cancelAction)
                }
            }
            .padding(16)
            .frame(minWidth: 640, minHeight: 420)
        }
    }
}

/// A unified diff with added lines green, removed lines red and hunk headers blue.
struct DiffText: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()), id: \.offset) { _, line in
                Text(line.isEmpty ? " " : String(line))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Self.color(line))
                    .fixedSize()
            }
        }
        .textSelection(.enabled)
    }

    static func color(_ line: Substring) -> Color {
        if line.hasPrefix("@@") { return .blue }
        if line.hasPrefix("+") { return .green }
        if line.hasPrefix("-") { return .red }
        return .primary
    }
}
