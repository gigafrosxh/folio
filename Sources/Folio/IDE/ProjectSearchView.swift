import SwiftUI
import FolioCore

/// The search side of the project sidebar (#398): query, options, replace, hits grouped by file.
struct ProjectSearchView: View {
    @ObservedObject var model: ProjectSearchModel
    let root: URL
    @State private var confirmReplace = false
    @FocusState private var queryFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            fields
            summary
            results
        }
        .padding(.top, 6)
        .onAppear { queryFocused = true }
        .confirmationDialog(
            "\(model.result.matches.count) Stellen in \(model.result.files.count) Dateien ersetzen?", isPresented: $confirmReplace
        ) {
            Button("Alle ersetzen", role: .destructive) { model.replace() }
        } message: {
            Text("Geschlossene Dateien werden sofort geändert, offene Tabs erst mit ⌘S gesichert.")
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                TextField("Suchen", text: $model.query).textFieldStyle(.roundedBorder).focused($queryFocused)
                    .onSubmit { model.run() }
                option("textformat", "Groß-/Kleinschreibung beachten", $model.caseSensitive)
                option("character.cursor.ibeam", "Ganzes Wort", $model.wholeWord)
                option("asterisk", "Regulärer Ausdruck", $model.regex)
            }
            HStack(spacing: 4) {
                TextField("Ersetzen", text: $model.replacement).textFieldStyle(.roundedBorder)
                Button("Alle") { confirmReplace = true }
                    .disabled(model.result.matches.isEmpty || model.isSearching)
                    .help("Alle Treffer ersetzen")
            }
            TextField("Dateien, z. B. *.swift, *.py", text: $model.include).textFieldStyle(.roundedBorder).font(.caption)
                .onSubmit { model.run() }
        }
        .padding(.horizontal, 10)
    }

    private func option(_ icon: String, _ label: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) { Image(systemName: icon) }
            .toggleStyle(.button)
            .help(label)
            .accessibilityLabel(label)
            .onChange(of: value.wrappedValue) { _, _ in model.run() }
    }

    @ViewBuilder private var summary: some View {
        Group {
            if let error = model.error {
                Text(error).foregroundStyle(.red)
            } else if model.isSearching {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Suche …")
                    Button("Abbrechen") { model.cancel() }.buttonStyle(.borderless)
                }
            } else if !model.query.isEmpty, model.result.filesSearched > 0 || !model.result.matches.isEmpty {
                let r = model.result
                Text(
                    r.matches.isEmpty
                        ? "Keine Treffer in \(r.filesSearched) Dateien."
                        : "\(r.matches.count) Treffer in \(r.files.count) Dateien\(r.truncated ? " (Suche nach \(ProjectSearch.maxMatches) beendet)" : "")."
                )
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(.horizontal, 10)
    }

    private var results: some View {
        let grouped = Dictionary(grouping: model.result.matches, by: \.file)
        return List {
            ForEach(model.result.files, id: \.self) { file in
                Section {
                    ForEach(grouped[file] ?? [], id: \.self) { match in
                        Button {
                            model.reveal(match)
                        } label: {
                            row(match)
                        }.buttonStyle(.plain)
                    }
                } header: {
                    HStack {
                        Text(ProjectFiles.relativePath(file, root: root)).lineLimit(1).truncationMode(.head)
                        Spacer()
                        Button("Ersetzen") { model.replace(in: [file]) }
                            .buttonStyle(.borderless).font(.caption)
                            .disabled(model.isSearching)
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func row(_ match: ProjectSearch.Match) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(match.line)").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(minWidth: 28, alignment: .trailing)
            Text(highlighted(match)).font(.system(.caption, design: .monospaced)).lineLimit(1)
        }
        .contentShape(Rectangle())
        .accessibilityLabel("Zeile \(match.line): \(match.lineText)")
    }

    /// The line with the hit marked; leading spaces are dropped so the hit stays visible.
    private func highlighted(_ match: ProjectSearch.Match) -> AttributedString {
        let line = match.lineText as NSString
        let trim = line.length - (match.lineText.drop { $0 == " " || $0 == "\t" } as Substring).utf16.count
        // A hit far to the right keeps only a little text before it, so it is not cut off.
        let start = max(min(trim, match.lineRange.location), match.lineRange.location - 24)
        let before = (start > trim ? "…" : "") + line.substring(with: NSRange(location: start, length: match.lineRange.location - start))
        let hit = line.substring(with: match.lineRange)
        let after = line.substring(from: NSMaxRange(match.lineRange))
        var result = AttributedString(before)
        var bold = AttributedString(hit)
        bold.font = .system(.caption, design: .monospaced).bold()
        bold.backgroundColor = .yellow.opacity(0.35)
        if !model.replacement.isEmpty {
            bold.strikethroughStyle = .single
            var new = AttributedString(model.replacement)
            new.foregroundColor = .green
            result += bold + new
        } else {
            result += bold
        }
        return result + AttributedString(after)
    }
}
