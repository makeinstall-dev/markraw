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
            CommandGroup(after: .sidebar) {
                Divider()
                Button(appState.darkMode ? "Switch to Light Mode" : "Switch to Dark Mode") {
                    appState.darkMode.toggle()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
        }
    }

    private func handleLaunchArguments() {
        // Support: ./MarkdownViewer /path/to/file-or-folder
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
            // Process any URLs received before AppState was ready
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
