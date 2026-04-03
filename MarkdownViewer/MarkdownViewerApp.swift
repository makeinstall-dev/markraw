import SwiftUI

@main
struct MarkdownViewerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState()
    @StateObject private var favoritesStore = FavoritesStore()

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(appState)
                .environmentObject(favoritesStore)
                .onAppear {
                    appDelegate.appState = appState
                    appState.startWatching()
                    appState.restoreSession()
                    handleLaunchArguments()
                }
                .onDisappear {
                    appState.saveSession()
                }
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New File...") { appState.newFile() }
                    .keyboardShortcut("n")
                Button("Open File...") { appState.openFilePanel() }
                    .keyboardShortcut("o")
                Button("Open Folder...") { appState.openFolderPanel() }
                    .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Save") {
                    appState.saveCurrentFile()
                }
                .keyboardShortcut("s")
                .disabled(appState.selectedFileURL == nil || !appState.hasUnsavedChanges)

                Button("Save As...") {
                    appState.saveAsFile()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(appState.selectedFileURL == nil)
            }
            CommandGroup(after: .toolbar) {
                Button("Refresh") { appState.refreshCurrentFile() }
                    .keyboardShortcut("r")
                    .disabled(appState.activeTab == nil)
                Divider()
                Button("Back") { appState.goBack() }
                    .keyboardShortcut("[")
                    .disabled(!appState.canGoBack)
                Button("Forward") { appState.goForward() }
                    .keyboardShortcut("]")
                    .disabled(!appState.canGoForward)
            }
            // Undo/Redo: provided automatically by macOS in the Edit menu
            // via the responder chain (NSTextView handles Cmd+Z / Cmd+Shift+Z)
            CommandGroup(after: .textEditing) {
                Button("Go to File...") {
                    appState.showCommandPalette = true
                }
                .keyboardShortcut("p")

                Button("Find File...") {
                    appState.focusFileSearch = true
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])

                Divider()

                Button("Toggle Edit Mode") {
                    appState.viewMode = appState.viewMode.next
                }
                .keyboardShortcut("e")
                .disabled(appState.selectedFileURL == nil)
            }
            // Tab commands (Cmd+W handled by AppDelegate key monitor)
            CommandGroup(before: .windowArrangement) {
                Button("Next Tab") {
                    appState.selectNextTab()
                }
                .keyboardShortcut(.tab, modifiers: [.control])
                .disabled(appState.tabs.count <= 1)

                Button("Previous Tab") {
                    appState.selectPreviousTab()
                }
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
                .disabled(appState.tabs.count <= 1)

                Divider()
            }
            CommandGroup(after: .sidebar) {
                Button("Toggle Sidebar") {
                    appState.isSidebarVisible.toggle()
                }
                .keyboardShortcut("b", modifiers: [.command])

                Button("Toggle Table of Contents") {
                    UserDefaults.standard.set(
                        !UserDefaults.standard.bool(forKey: "showTOC"),
                        forKey: "showTOC"
                    )
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Divider()

                Button("Toggle Full Screen") {
                    NSApp.keyWindow?.toggleFullScreen(nil)
                }
                .keyboardShortcut(.return, modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .help) {
                Button("Keyboard Shortcuts") {
                    HelpWindow.showShortcuts()
                }
                Link("GitHub Repository", destination: URL(string: "https://github.com/carlosrberto/markdown-viewer")!)
                Link("Report an Issue", destination: URL(string: "https://github.com/carlosrberto/markdown-viewer/issues")!)
            }
            CommandGroup(replacing: .appInfo) {
                Button("About Markdown Viewer") {
                    AboutWindow.show()
                }
                Divider()
                Button("Install Command Line Tool...") {
                    CLIInstaller.install()
                }
            }
        }

        Settings {
            SettingsView()
        }
    }

    private func handleLaunchArguments() {
        let args = CommandLine.arguments
        guard args.count > 1 else { return }
        let path = args[1]
        let url = URL(fileURLWithPath: path)
        appState.handleOpen(url: url)
    }
}

// MARK: - Help Window

enum HelpWindow {
    static func showShortcuts() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 420),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Keyboard Shortcuts"
        window.center()
        window.isReleasedWhenClosed = false
        let appTheme = AppTheme(rawValue: UserDefaults.standard.string(forKey: "appTheme") ?? "auto") ?? .auto
        window.contentView = NSHostingView(rootView: ShortcutsView().preferredColorScheme(appTheme.colorScheme))
        window.makeKeyAndOrderFront(nil)
    }
}

struct ShortcutsView: View {
    private let shortcuts: [(String, String)] = [
        ("Cmd + N", "New file"),
        ("Cmd + O", "Open file"),
        ("Cmd + Shift + O", "Open folder"),
        ("Cmd + S", "Save file"),
        ("Cmd + Shift + S", "Save as"),
        ("Cmd + W", "Close tab"),
        ("Ctrl + Tab", "Next tab"),
        ("Ctrl + Shift + Tab", "Previous tab"),
        ("Cmd + R", "Refresh current file"),
        ("Cmd + Z", "Undo (edit mode)"),
        ("Cmd + Shift + Z", "Redo (edit mode)"),
        ("Cmd + E", "Toggle edit mode"),
        ("Cmd + P", "Go to file (command palette)"),
        ("Cmd + Shift + F", "Filter files in sidebar"),
        ("Cmd + [", "Navigate back"),
        ("Cmd + ]", "Navigate forward"),
        ("Cmd + B", "Toggle sidebar"),
        ("Cmd + Shift + T", "Toggle Table of Contents"),
        ("Cmd + ,", "Settings"),
        ("Cmd + Shift + Return", "Toggle full screen"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shortcuts.enumerated()), id: \.offset) { index, shortcut in
                HStack {
                    Text(shortcut.0)
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                        .frame(width: 180, alignment: .trailing)
                    Text(shortcut.1)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 16)

                if index < shortcuts.count - 1 {
                    Divider().padding(.horizontal, 16)
                }
            }
        }
        .padding(.vertical, 16)
        .frame(width: 380)
    }
}

// MARK: - About Window

enum AboutWindow {
    static func show() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 260),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "About Markdown Viewer"
        window.center()
        window.isReleasedWhenClosed = false

        let appTheme = AppTheme(rawValue: UserDefaults.standard.string(forKey: "appTheme") ?? "auto") ?? .auto
        let view = NSHostingView(rootView: AboutView(version: version, build: build).preferredColorScheme(appTheme.colorScheme))
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
    }
}

struct AboutView: View {
    let version: String
    let build: String

    var body: some View {
        VStack(spacing: 16) {
            // App icon
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 80, height: 80)
            }

            // App name
            Text("Markdown Viewer")
                .font(.title2)
                .fontWeight(.semibold)

            // Version
            Text("Version \(version) (\(build))")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Author
            HStack(spacing: 4) {
                Text("by")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Link("carlosrberto", destination: URL(string: "https://github.com/carlosrberto")!)
                    .font(.caption)
            }

            // GitHub link
            Link("View on GitHub", destination: URL(string: "https://github.com/carlosrberto/markdown-viewer")!)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 300, height: 260)
    }
}

// MARK: - CLI Installer

enum CLIInstaller {
    static let commandName = "mdv"
    static let installPath = "/usr/local/bin/\(commandName)"

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: installPath)
    }

    static var scriptContent: String {
        """
        #!/bin/bash
        # mdv — Markdown Viewer command line tool
        # Opens files and folders in Markdown Viewer.
        #
        # Usage:
        #   mdv README.md
        #   mdv docs/
        #   mdv file1.md file2.md folder/

        APP_NAME="MarkdownViewer"

        open_mdv() {
            open -a "$APP_NAME" "$@" 2>/dev/null && return
            # Fallback: try with space in name (for /Applications installs)
            open -a "Markdown Viewer" "$@" 2>/dev/null && return
            echo "Error: Markdown Viewer app not found. Make sure it has been launched at least once." >&2
            exit 1
        }

        if [ $# -eq 0 ]; then
            open_mdv
        else
            for arg in "$@"; do
                # Resolve to absolute path
                if [ -e "$arg" ]; then
                    abs="$(cd "$(dirname "$arg")" 2>/dev/null && pwd)/$(basename "$arg")"
                    open_mdv "$abs"
                else
                    echo "Error: $arg not found" >&2
                fi
            done
        fi
        """
    }

    static func install() {
        // Check if already installed
        if isInstalled {
            let current = (try? String(contentsOfFile: installPath, encoding: .utf8)) ?? ""
            if current.contains("Markdown Viewer") {
                showAlert(
                    title: "Already Installed",
                    message: "The `\(commandName)` command is already installed at \(installPath).\n\nUsage:\n  mdv README.md\n  mdv docs/",
                    style: .informational
                )
                return
            }
            // Different tool at same path
            let overwrite = showConfirm(
                title: "File Exists",
                message: "A different file already exists at \(installPath). Do you want to replace it with the Markdown Viewer CLI tool?"
            )
            if !overwrite { return }
        }

        // Ensure /usr/local/bin exists
        let binDir = "/usr/local/bin"
        if !FileManager.default.fileExists(atPath: binDir) {
            runPrivileged("mkdir -p \(binDir)")
        }

        // Write script via privileged helper (needs admin password)
        let tempPath = NSTemporaryDirectory() + commandName
        do {
            try scriptContent.write(toFile: tempPath, atomically: true, encoding: .utf8)
        } catch {
            showAlert(title: "Error", message: "Failed to create temporary file: \(error.localizedDescription)", style: .critical)
            return
        }

        let success = runPrivileged("cp '\(tempPath)' '\(installPath)' && chmod +x '\(installPath)'")
        try? FileManager.default.removeItem(atPath: tempPath)

        if success {
            showAlert(
                title: "Installed",
                message: "The `\(commandName)` command has been installed.\n\nUsage:\n  mdv README.md\n  mdv path/to/folder/\n  mdv file1.md file2.md",
                style: .informational
            )
        }
    }

    static func uninstall() {
        guard isInstalled else { return }
        let success = runPrivileged("rm '\(installPath)'")
        if success {
            showAlert(
                title: "Uninstalled",
                message: "The `\(commandName)` command has been removed.",
                style: .informational
            )
        }
    }

    @discardableResult
    private static func runPrivileged(_ command: String) -> Bool {
        let script = "do shell script \"\(command.replacingOccurrences(of: "\"", with: "\\\""))\" with administrator privileges"
        guard let appleScript = NSAppleScript(source: script) else { return false }
        var error: NSDictionary?
        appleScript.executeAndReturnError(&error)
        if let error {
            let message = error[NSAppleScript.errorMessage] as? String ?? "Unknown error"
            if !message.contains("User canceled") {
                showAlert(title: "Error", message: message, style: .critical)
            }
            return false
        }
        return true
    }

    private static func showAlert(title: String, message: String, style: NSAlert.Style) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = style
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private static func showConfirm(title: String, message: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Replace")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
}

// MARK: - AppDelegate handles "open -a" and double-click events

class AppDelegate: NSObject, NSApplicationDelegate {
    var appState: AppState? {
        didSet {
            if let appState, !pendingURLs.isEmpty {
                for url in pendingURLs {
                    appState.handleOpen(url: url)
                }
                pendingURLs.removeAll()
            }
        }
    }
    private var pendingURLs: [URL] = []
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Intercept Cmd+W: close tab first, close window only when no tabs remain
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.modifierFlags.contains(.command),
                  !event.modifierFlags.contains(.shift),
                  event.charactersIgnoringModifiers == "w" else { return event }

            guard let appState = self?.appState else { return event }

            if appState.activeTab != nil {
                appState.closeActiveTab()
                return nil // consume event — don't close window
            }

            return event // no tabs — let system close the window
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            if let appState {
                appState.handleOpen(url: url)
            } else {
                pendingURLs.append(url)
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let appState else { return .terminateNow }

        let unsavedTabs = appState.tabs.filter { $0.content != $0.contentOnDisk }
        guard !unsavedTabs.isEmpty else { return .terminateNow }

        let count = unsavedTabs.count
        let fileNames = unsavedTabs.map { $0.fileURL.lastPathComponent }.joined(separator: ", ")

        let alert = NSAlert()
        alert.messageText = "Unsaved Changes"
        alert.informativeText = count == 1
            ? "\"\(fileNames)\" has unsaved changes. Do you want to save before quitting?"
            : "\(count) files have unsaved changes: \(fileNames)"
        alert.addButton(withTitle: "Save All and Quit")
        alert.addButton(withTitle: "Discard and Quit")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            for tab in unsavedTabs {
                try? tab.content.write(to: tab.fileURL, atomically: true, encoding: .utf8)
            }
            return .terminateNow
        case .alertSecondButtonReturn:
            return .terminateNow
        default:
            return .terminateCancel
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState?.saveSession()
    }
}
