// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

// MARK: - Help Window

enum HelpWindow {
    static func showShortcuts() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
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
    private struct Group: Identifiable {
        let title: String
        let items: [(String, String)]
        var id: String { title }
    }

    private let leftColumn: [Group] = [
        Group(title: "Files", items: [
            ("⌘N", "New file"),
            ("⌘O", "Open file"),
            ("⌘⇧O", "Open folder"),
            ("⌘S", "Save file"),
            ("⌘⇧S", "Save as"),
            ("⌘D", "Toggle favorite"),
            ("⌘W", "Close tab"),
        ]),
        Group(title: "Editing", items: [
            ("⌘E", "Toggle edit mode"),
            ("⌘Z", "Undo"),
            ("⌘⇧Z", "Redo"),
            ("⌘R", "Refresh file"),
        ]),
        Group(title: "Navigation", items: [
            ("⌘P", "Go to file"),
            ("⌘[", "Navigate back"),
            ("⌘]", "Navigate forward"),
            ("⌃⇥", "Next tab"),
            ("⌃⇧⇥", "Previous tab"),
        ]),
    ]

    private let rightColumn: [Group] = [
        Group(title: "View", items: [
            ("⌘B", "Toggle sidebar"),
            ("⌘⇧.", "Show all files"),
            ("⌘⇧T", "Toggle Table of Contents"),
            ("⌘+/=", "Increase font size"),
            ("⌘-", "Decrease font size"),
            ("⌘0", "Reset zoom"),
            ("⌘⇧↩", "Toggle full screen"),
        ]),
        Group(title: "Search", items: [
            ("⌘F", "Find in file"),
            ("⌘⇧F", "Find in all files"),
            ("⌘⌥F", "Filter files in sidebar"),
        ]),
        Group(title: "General", items: [
            ("⌘,", "Settings"),
        ]),
    ]

    /// Space out a symbol cluster ("⌘⇧O" -> "⌘ ⇧ O") so the glyphs don't crowd.
    private func spaced(_ keys: String) -> String {
        keys.map(String.init).joined(separator: " ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            column(leftColumn)
            column(rightColumn)
        }
        .padding(20)
        .frame(width: 600, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func column(_ groups: [Group]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 5) {
                    Text(group.title.uppercased())
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(.tertiary)
                    ForEach(Array(group.items.enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 10) {
                            Text(spaced(item.0))
                                .font(.system(.callout, design: .monospaced))
                                .fontWeight(.medium)
                                .frame(width: 86, alignment: .trailing)
                            Text(item.1)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
