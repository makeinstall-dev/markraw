// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

@main
struct MarkrawApp: App {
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

                Divider()

                Button("Export as PDF...") {
                    appState.exportToPDF()
                }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(appState.selectedFileURL == nil)

                Button("Export as HTML...") {
                    appState.exportToHTML()
                }
                .disabled(appState.selectedFileURL == nil)

                Divider()

                Button(activeFileIsFavorite ? "Remove from Favorites" : "Add to Favorites") {
                    if let url = appState.selectedFileURL { favoritesStore.toggle(url) }
                }
                .keyboardShortcut("d")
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

                Button("Find in File...") {
                    appState.focusInFileSearch = true
                }
                .keyboardShortcut("f")
                // Only in preview: in edit/split the NSTextView keeps the native
                // Cmd+F find bar (in-file search highlights the rendered preview).
                .disabled(appState.selectedFileURL == nil || appState.viewMode != .preview)

                Button("Find in All Files...") {
                    appState.isSidebarVisible = true
                    appState.activeSidebarPanel = .search
                    appState.focusGlobalSearch = true
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])

                Button("Filter Files in Sidebar...") {
                    appState.isSidebarVisible = true
                    appState.activeSidebarPanel = .explorer
                    appState.focusFileSearch = true
                }
                .keyboardShortcut("f", modifiers: [.command, .option])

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

                Toggle("Show All Files", isOn: Binding(
                    get: { appState.showAllFiles },
                    set: { appState.setShowAllFiles($0) }
                ))
                .keyboardShortcut(".", modifiers: [.command, .shift])

                Button("Toggle Table of Contents") {
                    UserDefaults.standard.set(
                        !UserDefaults.standard.bool(forKey: "showTOC"),
                        forKey: "showTOC"
                    )
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Divider()

                // Font size — acts on the active surface (preview in preview
                // mode, otherwise the editor).
                Button("Increase Font Size") { appState.increaseActiveFontSize() }
                    .keyboardShortcut("+", modifiers: [.command])
                    .disabled(appState.activeTab == nil)
                Button("Decrease Font Size") { appState.decreaseActiveFontSize() }
                    .keyboardShortcut("-", modifiers: [.command])
                    .disabled(appState.activeTab == nil)
                Button("Reset Zoom") { appState.resetActiveFontSize() }
                    .keyboardShortcut("0", modifiers: [.command])
                    .disabled(appState.activeTab == nil)

                Divider()

                Button("Toggle Full Screen") {
                    NSApp.keyWindow?.toggleFullScreen(nil)
                }
                .keyboardShortcut(.return, modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .help) {
                Link("User Guide", destination: URL(string: "https://github.com/carlosrberto/markraw-app/blob/main/docs/USER_GUIDE.md")!)
                Button("Keyboard Shortcuts") {
                    HelpWindow.showShortcuts()
                }
                Divider()
                Link("Changelog", destination: URL(string: "https://github.com/carlosrberto/markraw-app/blob/main/CHANGELOG.md")!)
                Link("Report an Issue", destination: URL(string: "https://github.com/carlosrberto/markraw-app/issues")!)
                Link("GitHub Repository", destination: URL(string: "https://github.com/carlosrberto/markraw-app")!)
            }
            CommandGroup(replacing: .appInfo) {
                Button("About Markraw") {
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

    /// Whether the active tab's file is currently favorited — drives the
    /// File-menu toggle title (Add/Remove from Favorites).
    private var activeFileIsFavorite: Bool {
        guard let url = appState.selectedFileURL else { return false }
        return favoritesStore.isFavorite(url)
    }

    private func handleLaunchArguments() {
        let args = CommandLine.arguments
        guard args.count > 1 else { return }
        let path = args[1]
        let url = URL(fileURLWithPath: path)
        appState.handleOpen(url: url)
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
        alert.messageText = String(localized: "Unsaved Changes", comment: "Title of the alert shown when quitting with unsaved files")
        // Plural-varied in the String Catalog on the file count (%lld); %@ is the
        // comma-separated list of file names (user data — never translated).
        alert.informativeText = String(
            localized: "\(count) files have unsaved changes: \(fileNames)",
            comment: "Alert body when quitting with unsaved files. Vary by plural on the count."
        )
        alert.addButton(withTitle: String(localized: "Save All and Quit", comment: "Alert button: save every unsaved file, then quit"))
        alert.addButton(withTitle: String(localized: "Discard and Quit", comment: "Alert button: quit without saving changes"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Alert button: cancel quitting"))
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
