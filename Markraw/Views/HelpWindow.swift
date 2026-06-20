import SwiftUI
import AppKit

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
        ("Cmd + P", "Go to file"),
        ("Cmd + F", "Find in file"),
        ("Cmd + Shift + F", "Find in all files"),
        ("Cmd + Option + F", "Filter files in sidebar"),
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
