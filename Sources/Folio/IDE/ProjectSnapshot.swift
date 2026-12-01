import AppKit
import SwiftUI

/// Self-test picture of the IDE (#397): the workspace view in an offscreen window, unlock check left out.
@MainActor
enum ProjectSnapshot {
    static func run(_ spec: String) {
        let parts = spec.split(separator: "|").map(String.init)
        guard parts.count >= 3 else { return print("PROJECT usage: <folder>|<file>|<png>[|<search>]") }
        let root = URL(fileURLWithPath: parts[0])
        let host = NSHostingView(
            rootView: ProjectSnapshotHost(root: root, file: root.appendingPathComponent(parts[1]), query: parts.count > 3 ? parts[3] : nil)
                .environmentObject(ThemeManager.shared)
                .frame(width: 1100, height: 700))
        let window = NSWindow(
            contentRect: NSRect(x: -4000, y: -4000, width: 1100, height: 700), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = host
        window.orderBack(nil)
        // Language servers need a few seconds for their first diagnostics (#401).
        let delay = Double(ProcessInfo.processInfo.environment["FOLIO_PROJECT_SNAPSHOT_DELAY"] ?? "") ?? 2.5
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            host.layoutSubtreeIfNeeded()
            print(LayoutDebug.savePNG(of: host, to: parts[2]) ? "PROJECT snapshot \(parts[2])" : "PROJECT snapshot failed")
            fflush(stdout)
            window.orderOut(nil)
        }
    }
}

private struct ProjectSnapshotHost: View {
    let root: URL
    let file: URL
    let query: String?
    @StateObject private var workspace: ProjectWorkspace

    init(root: URL, file: URL, query: String?) {
        self.root = root
        self.file = file
        self.query = query
        _workspace = StateObject(wrappedValue: ProjectWorkspace(root: root))
    }

    var body: some View {
        ProjectWorkspaceContent(workspace: workspace)
            .onAppear {
                workspace.selectedEntry = file
                workspace.open(file)
                if let command = ProcessInfo.processInfo.environment["FOLIO_PROJECT_RUN"] {
                    workspace.panel = .output
                    workspace.runs.run(.init(name: "Selbsttest", command: command))
                }
                if query == "#git" {
                    workspace.sidebarMode = .git
                    workspace.git.refresh()
                } else if let query {
                    workspace.sidebarMode = .search
                    workspace.search.query = query
                    workspace.search.replacement = "Folder"
                    workspace.search.run()
                }
            }
    }
}
