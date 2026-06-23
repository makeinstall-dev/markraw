// SPDX-License-Identifier: GPL-3.0-or-later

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
        ("⌘N", "New file"),
        ("⌘O", "Open file"),
        ("⌘⇧O", "Open folder"),
        ("⌘S", "Save file"),
        ("⌘⇧S", "Save as"),
        ("⌘D", "Toggle favorite (active file)"),
        ("⌘W", "Close tab"),
        ("⌃⇥", "Next tab"),
        ("⌃⇧⇥", "Previous tab"),
        ("⌘R", "Refresh current file"),
        ("⌘Z", "Undo (edit mode)"),
        ("⌘⇧Z", "Redo (edit mode)"),
        ("⌘E", "Toggle edit mode"),
        ("⌘P", "Go to file"),
        ("⌘F", "Find in file"),
        ("⌘⇧F", "Find in all files"),
        ("⌘⌥F", "Filter files in sidebar"),
        ("⌘[", "Navigate back"),
        ("⌘]", "Navigate forward"),
        ("⌘B", "Toggle sidebar"),
        ("⌘⇧.", "Show all files in sidebar"),
        ("⌘⇧T", "Toggle Table of Contents"),
        ("⌘+", "Increase font size (editor/preview)"),
        ("⌘-", "Decrease font size (editor/preview)"),
        ("⌘0", "Reset font size"),
        ("⌘,", "Settings"),
        ("⌘⇧↩", "Toggle full screen"),
    ]

    /// Space out a symbol cluster ("⌘⇧O" -> "⌘ ⇧ O") so the glyphs don't crowd.
    private func spaced(_ keys: String) -> String {
        keys.map(String.init).joined(separator: " ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shortcuts.enumerated()), id: \.offset) { index, shortcut in
                HStack {
                    Text(spaced(shortcut.0))
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                        .frame(width: 90, alignment: .trailing)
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
