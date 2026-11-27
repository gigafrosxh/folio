import Combine
import Foundation
import FolioCore

/// The Git side of a project window (#400). Every git call runs off the main thread.
@MainActor
final class ProjectGitModel: ObservableObject {
    @Published private(set) var isRepository = false
    @Published private(set) var status = GitClient.Status()
    @Published private(set) var branches: [String] = []
    @Published private(set) var busy: String?
    @Published var message = ""
    @Published var error: String?
    /// The diff on screen: path, staged side, text.
    @Published var diff: (path: String, staged: Bool, text: String)?
    private let git: GitClient
    private let root: URL

    init(root: URL) {
        self.root = root
        git = GitClient(root: root)
    }

    var staged: [GitClient.Change] { status.changes.filter { $0.staged != nil } }
    var unstaged: [GitClient.Change] { status.changes.filter { $0.unstaged != nil } }

    /// Badge letter for a file in the tree: the unstaged state wins, as that is what differs from the last save.
    func badge(for url: URL) -> GitClient.Change.Kind? {
        guard isRepository else { return nil }
        let path = ProjectFiles.relativePath(url, root: root)
        guard let change = status.changes.first(where: { $0.path == path }) else { return nil }
        return change.unstaged ?? change.staged
    }

    func refresh() {
        let git = self.git
        Task {
            let (repo, status, branches) = await Task.detached { () -> (Bool, GitClient.Status, [String]) in
                guard git.isRepository else { return (false, GitClient.Status(), []) }
                return (true, (try? git.status()) ?? GitClient.Status(), (try? git.branches()) ?? [])
            }.value
            isRepository = repo
            self.status = status
            self.branches = branches
            if let shown = diff, !status.changes.contains(where: { $0.path == shown.path }) { diff = nil }
        }
    }

    /// Runs a git action in the background, shows its error, then reloads the status.
    private func perform(_ label: String, _ action: @escaping @Sendable (GitClient) throws -> String?) {
        guard busy == nil else { return }
        busy = label
        error = nil
        let git = self.git
        Task {
            let result = await Task.detached { () -> Result<String?, Error> in Result { try action(git) } }.value
            busy = nil
            switch result {
            case .success: break
            case .failure(let failure): error = failure.localizedDescription
            }
            refresh()
        }
    }

    func stage(_ change: GitClient.Change) {
        perform("Vormerken") {
            try $0.stage([change.path])
            return nil
        }
    }
    func unstage(_ change: GitClient.Change) {
        perform("Zurücknehmen") {
            try $0.unstage([change.path])
            return nil
        }
    }
    func stageAll() {
        let paths = unstaged.map(\.path)
        perform("Vormerken") {
            try $0.stage(paths)
            return nil
        }
    }

    func commit() {
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !staged.isEmpty else { return }
        perform("Commit") {
            try $0.commit(message: text)
            return nil
        }
        message = ""
    }

    func switchTo(_ branch: String) {
        perform("Branch wechseln") {
            try $0.switchBranch(branch)
            return nil
        }
    }
    func createBranch(_ name: String) {
        perform("Branch anlegen") {
            try $0.switchBranch(name, create: true)
            return nil
        }
    }
    func pull() { perform("Pull") { try $0.pull() } }
    func push() { perform("Push") { try $0.push() } }

    func showDiff(_ change: GitClient.Change, staged: Bool) {
        let git = self.git
        Task {
            let text = await Task.detached { (try? git.diff(change.path, staged: staged)) ?? "" }.value
            diff = (change.path, staged, text)
        }
    }
}
