import SwiftUI

@main
struct MarkdownViewerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(appState)
                .onAppear {
                    appDelegate.appState = appState
                    appState.startWatching()
                    handleLaunchArguments()
                }
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open File...") { appState.openFilePanel() }
                    .keyboardShortcut("o")
                Button("Open Folder...") { appState.openFolderPanel() }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
            }
            CommandGroup(after: .toolbar) {
                Button("Refresh") { appState.refreshCurrentFile() }
                    .keyboardShortcut("r")
                Divider()
                Button("Back") { appState.goBack() }
                    .keyboardShortcut("[")
                    .disabled(!appState.canGoBack)
                Button("Forward") { appState.goForward() }
                    .keyboardShortcut("]")
                    .disabled(!appState.canGoForward)
            }
            // Shell command installer
            CommandGroup(after: .appInfo) {
                Button("Install Command Line Tool...") {
                    CLIInstaller.install()
                }
                Divider()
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
        # Uses bundle ID so it works from any install location.
        #
        # Usage:
        #   mdv README.md
        #   mdv docs/
        #   mdv file1.md file2.md folder/

        BUNDLE_ID="com.carlosroberto.markdown-viewer"

        if [ $# -eq 0 ]; then
            open -b "$BUNDLE_ID"
        else
            for arg in "$@"; do
                open -b "$BUNDLE_ID" "$(cd "$(dirname "$arg")" 2>/dev/null && pwd)/$(basename "$arg")"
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

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        if let appState {
            appState.handleOpen(url: url)
        } else {
            pendingURLs.append(url)
        }
    }
}
