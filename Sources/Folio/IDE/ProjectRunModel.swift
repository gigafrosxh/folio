import AppKit
import Combine
import FolioCore

/// Run configurations of a project window and their output (#399).
@MainActor
final class ProjectRunModel: ObservableObject {
    @Published private(set) var config: ProjectConfig
    @Published var selectedID: UUID?
    @Published private(set) var output = ""
    @Published private(set) var running: RunConfiguration?
    @Published private(set) var exitStatus: Int32?
    @Published private(set) var problems: [ProblemLocation] = []
    private var terminal: PseudoTerminal?
    private let root: URL
    private let limit = 400_000

    init(root: URL) {
        self.root = root
        config = ProjectConfig.load(from: root)
        selectedID = config.runConfigurations.first?.id
    }

    /// Saved configurations, or the project's typical commands while none are saved.
    var available: [RunConfiguration] {
        config.runConfigurations.isEmpty ? ProjectConfig.suggestions(for: root) : config.runConfigurations
    }

    var selected: RunConfiguration? { available.first { $0.id == selectedID } ?? available.first }

    func save(_ configurations: [RunConfiguration]) throws {
        let new = ProjectConfig(runConfigurations: configurations)
        try new.save(to: root)
        config = new
        if !configurations.contains(where: { $0.id == selectedID }) { selectedID = configurations.first?.id }
    }

    /// Starts a configuration in the login shell; a running one is stopped first.
    func run(_ configuration: RunConfiguration? = nil) {
        guard let configuration = configuration ?? selected else { return }
        stop()
        output = "$ \(configuration.command)\n"
        problems = []
        finishedDirectory = nil
        exitStatus = nil
        var environment = InterpreterLocator.shared.environment
        for (key, value) in configuration.environment { environment[key] = value }
        let shell = environment["SHELL"] ?? "/bin/zsh"
        let directory = configuration.workingDirectory(in: root)
        do {
            let t = try PseudoTerminal(command: [shell, "-l", "-c", configuration.command], directory: directory, environment: environment)
            t.onOutput = { [weak self] chunk in
                let clean = TerminalText.clean(chunk)
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.append(clean) } }
            }
            // The exit can arrive before the last output chunk; a short pause lets the output finish first (#403).
            t.onExit = { [weak self] status in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { MainActor.assumeIsolated { self?.finished(status, directory: directory) } }
            }
            terminal = t
            running = configuration
        } catch {
            output += error.localizedDescription + "\n"
        }
    }

    func stop() {
        guard let terminal else { return }
        terminal.onOutput = nil
        terminal.onExit = nil
        terminal.terminate()
        self.terminal = nil
        if running != nil { output += "\n[Gestoppt]\n" }
        running = nil
    }

    /// Typed input for programs that ask questions.
    func send(_ line: String) { terminal?.send(line + "\n") }

    private func append(_ text: String) {
        output += text
        if output.count > limit { output = String(output.suffix(limit)) }
        // Output that still arrives after the end counts for the problems too.
        if running == nil, let directory = finishedDirectory { problems = ProblemParser.parse(output, directory: directory, root: root) }
    }

    /// Where the last finished run ran; set when it ends.
    private var finishedDirectory: URL?

    private func finished(_ status: Int32, directory: URL) {
        terminal = nil
        running = nil
        exitStatus = status
        finishedDirectory = directory
        append(status == 0 ? "\n[Fertig]\n" : "\n[Beendet mit Status \(status)]\n")
        problems = ProblemParser.parse(output, directory: directory, root: root)
    }
}
