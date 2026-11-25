import AppKit
import SwiftUI
import FolioCore

/// FOLIO_BACKGROUND=1 with a throwaway FOLIO_LIBRARY: self-tests that never show a window or take the focus.
enum BackgroundRun {
    static let isOn: Bool = {
        let env = ProcessInfo.processInfo.environment
        return env["FOLIO_BACKGROUND"] != nil && env["FOLIO_LIBRARY"] != nil
    }()

    /// Runs before Core Animation commits, so a new window is transparent from its first frame on.
    @MainActor static func start() {
        // Never restore windows or ask about it after an earlier crash of a test run: the prompt would block every
        // background run (#195). Registered defaults are not written to disk.
        // An AppKit exception in a test run is logged (with its reason) instead of ending the run, so the log says what
        // happened; the run still fails through the check that follows (#223).
        UserDefaults.standard.register(defaults: [
            "ApplePersistenceIgnoreState": true, "NSQuitAlwaysKeepsWindows": false, "NSApplicationCrashOnExceptions": false
        ])
        NSApp.setActivationPolicy(.accessory)
        let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { _, _ in
            MainActor.assumeIsolated {
                for window in NSApp.windows where window.alphaValue != 0 {
                    window.alphaValue = 0
                    window.ignoresMouseEvents = true
                }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }

    /// Test runs only: AppKit decides about crashing on exceptions before the delegate runs, and the crash report
    /// carries no reason. Logs every reported exception with its reason and stack to stderr first (#223).
    @MainActor static func logExceptions() {
        UserDefaults.standard.register(defaults: ["NSApplicationCrashOnExceptions": false])
        let selector = #selector(NSApplication.reportException(_:))
        guard let method = class_getInstanceMethod(NSApplication.self, selector) else { return }
        typealias Report = @convention(c) (NSApplication, Selector, NSException) -> Void
        let original = unsafeBitCast(method_getImplementation(method), to: Report.self)
        let block: @convention(block) (NSApplication, NSException) -> Void = { app, exception in
            let text =
                "*** Exception \(exception.name.rawValue): \(exception.reason ?? "-")\n"
                + exception.callStackSymbols.prefix(40).joined(separator: "\n") + "\n"
            FileHandle.standardError.write(Data(text.utf8))
            print(text)
            original(app, selector, exception)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let services = FolioServices()

    func applicationWillFinishLaunching(_ notification: Notification) {
        if BackgroundRun.isOn { MainActor.assumeIsolated { BackgroundRun.start() } }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !BackgroundRun.isOn {
            // Needed when started as a bare binary (`swift run`); harmless inside the .app bundle.
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }
        ShortcutCenter.shared.install()
        // Test runs against a throwaway library never ask for updates: the sheet would take the keyboard.
        if ThemeManager.shared.settings.askForUpdatesOnLaunch, ProcessInfo.processInfo.environment["FOLIO_LIBRARY"] == nil {
            // Quietly; the sheet only appears when an update is actually available.
            MainActor.assumeIsolated { UpdateManager.shared.check(silently: true) }
        }
        LayoutDebug.runIfRequested()
        MainActor.assumeIsolated {
            BackupManager.shared.start()
            CaptureService.shared.start()
            // A stored unlock key is confirmed online at launch (#395); without one nothing is sent.
            _ = ProAccess.shared
            // „Dienste › Zu Folio hinzufügen“ and text dropped on the Dock icon (#90, #91).
            NSApp.servicesProvider = services
            NSUpdateDynamicServices()
            WidgetFeed.shared.start()
            if !BackgroundRun.isOn { QuickAccessSettings.apply() }
        }
        // Load the on-device model in the background so the first suggestion comes quickly.
        if ThemeManager.shared.settings.aiPredictions { TextPredictor.prewarm() }
    }

    /// Notes that cannot be saved hold the quit until the user decides (#189). A background test run quits.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        MainActor.assumeIsolated {
            let store = NoteStore.shared
            var unsaved = store.unsavedAfterSaving()
            while !unsaved.isEmpty, !BackgroundRun.isOn {
                switch UnsavedOnQuit.ask(unsaved) {
                case .retry: unsaved = store.unsavedAfterSaving()
                case .cancel: return .terminateCancel
                case .quitAnyway: return .terminateNow
                }
            }
            return .terminateNow
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            // An unanswered conflict on quit: keep both versions rather than lose either.
            if let conflict = NoteStore.shared.conflict { NoteStore.shared.resolve(conflict, .keepBoth) }
            NoteStore.shared.saveAll()
            TerminalSession.closeAll()
            RunManager.shared.stopAll()
            LSPCompleter.shared.shutdownAll()
            KernelManager.shared.shutdownAll()
        }
    }

    /// folio:// links from other apps, Shortcuts or the browser (#89); files dropped on the Dock icon (#91).
    func application(_ application: NSApplication, open urls: [URL]) {
        MainActor.assumeIsolated {
            for url in urls where !url.isFileURL { DeepLinks.handle(url) }
            let files = urls.filter(\.isFileURL)
            if !files.isEmpty { DropCapture.report(DropCapture.open(files)) }
        }
    }

    /// With the menu bar icon Folio keeps running when the last window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        MainActor.assumeIsolated { !ThemeManager.shared.settings.menuBarIcon }
    }

    /// Clicking the Dock icon with no window open brings the main window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { MainActor.assumeIsolated { QuickAccessSettings.showMainWindow(QuickAccessSettings.opener) } }
        return true
    }

    /// ⌘V when no text field has focus (e.g. right after picking a note in the list): the end of the
    /// responder chain lands here, and files or images go into the open note.
    @objc func paste(_ sender: Any?) {
        if ProcessInfo.processInfo.environment["FOLIO_LAYOUT_DUMP"] != nil { print("LAYOUT app delegate paste") }
        NotificationCenter.default.post(name: .folioPasteboard, object: NSPasteboard.general)
    }
}

/// Entry point: the test-mode check has to run before anything touches UserDefaults (#136).
@main
enum FolioMain {
    @MainActor static func main() {
        if let refusal = TestIsolation.refusal(bundleID: Bundle.main.bundleIdentifier, environment: ProcessInfo.processInfo.environment) {
            FileHandle.standardError.write(Data((refusal + "\n").utf8))
            exit(78)
        }
        if ProcessInfo.processInfo.environment["FOLIO_LIBRARY"] != nil { BackgroundRun.logExceptions() }
        FolioApp.main()
    }
}

struct FolioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = NoteStore.shared
    @StateObject private var theme = ThemeManager.shared

    var body: some Scene {
        WindowGroup("Folio", id: "main") {
            ContentView()
                .environmentObject(store)
                .environmentObject(theme)
                .preferredColorScheme(theme.settings.appearance.colorScheme)
                .tint(theme.accent)
                .frame(minWidth: 900, minHeight: 560)
        }
        .windowStyle(.hiddenTitleBar)
        .commands { FolioCommands(store: store) }

        // A note in its own window (Ablage › In neuem Fenster öffnen).
        WindowGroup("Notiz", id: "note", for: UUID.self) { $id in
            NoteWindowView(noteID: id)
                .environmentObject(store)
                .environmentObject(theme)
                .preferredColorScheme(theme.settings.appearance.colorScheme)
                .tint(theme.accent)
        }
        .defaultSize(width: 760, height: 820)

        // A folder as a project in the IDE (#397), an extra feature (#395).
        WindowGroup("Projekt", id: "project", for: URL.self) { $url in
            if let url {
                ProjectWindowView(root: url)
                    .environmentObject(theme)
                    .preferredColorScheme(theme.settings.appearance.colorScheme)
                    .tint(theme.accent)
            }
        }
        .defaultSize(width: 1100, height: 760)

        // All notes and their links (#110).
        Window("Graph", id: "graph") {
            GraphWindow()
                .environmentObject(store)
                .environmentObject(theme)
                .preferredColorScheme(theme.settings.appearance.colorScheme)
                .tint(theme.accent)
        }
        .defaultSize(width: 1000, height: 720)

        // Menu bar icon (#85), optional in Settings › Schnellzugriff.
        MenuBarExtra(
            "Folio", systemImage: "note.text",
            isInserted: Binding(
                get: { theme.settings.menuBarIcon && !BackgroundRun.isOn }, set: { v in if theme.settings.menuBarIcon != v { theme.settings.menuBarIcon = v } })
        ) {
            MenuBarPanel()
                .environmentObject(store)
                .environmentObject(theme)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(theme)
                .environmentObject(store)
                .preferredColorScheme(theme.settings.appearance.colorScheme)
                .tint(theme.accent)
        }
    }
}
