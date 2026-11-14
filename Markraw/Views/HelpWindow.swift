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
        window.title = String(localized: "Keyboard Shortcuts", comment: "Title of the keyboard shortcuts window")
        window.center()
        window.isReleasedWhenClosed = false
        // Hosted outside the scenes' `.defaultAppStorage`: a view in here that
        // uses @AppStorage needs `.defaultAppStorage(LaunchMode.defaults)`.
        // `.themedWindowContent()` follows theme changes while it's open.
        window.contentView = NSHostingView(rootView: ShortcutsView()
            .themedWindowContent()
            .defaultAppStorage(LaunchMode.defaults))
        window.makeKeyAndOrderFront(nil)
    }
}

struct ShortcutsView: View {
    private struct Group: Identifiable {
        let title: String
        let items: [(String, String)]
        var id: String { title }
    }

    // Shortcut descriptions are localized via String(localized:); the key
    // symbols (⌘N, ⌘⇧O, …) are universal and stay untranslated.
    private let leftColumn: [Group] = [
        Group(title: String(localized: "Files", comment: "Keyboard-shortcut section header: file commands"), items: [
            ("⌘N", String(localized: "New file", comment: "Shortcut description")),
            ("⌘⇧N", String(localized: "New window", comment: "Shortcut description")),
            ("⌘O", String(localized: "Open file", comment: "Shortcut description")),
            ("⌘⇧O", String(localized: "Open folder", comment: "Shortcut description")),
            ("⌘S", String(localized: "Save file", comment: "Shortcut description")),
            ("⌘⇧S", String(localized: "Save as", comment: "Shortcut description")),
            ("⌘⌥P", String(localized: "Export as PDF", comment: "Save panel title when exporting the current document to PDF; also the Export as PDF line in the Keyboard Shortcuts window")),
            ("⌘D", String(localized: "Toggle favorite", comment: "Shortcut description")),
            ("⌘W", String(localized: "Close tab", comment: "Shortcut description")),
        ]),
        Group(title: String(localized: "Editing", comment: "Keyboard-shortcut section header: editing commands"), items: [
            ("⌘E", String(localized: "Toggle edit mode", comment: "Shortcut description")),
            ("⌘Z", String(localized: "Undo", comment: "Shortcut description")),
            ("⌘⇧Z", String(localized: "Redo", comment: "Shortcut description")),
        ]),
        Group(title: String(localized: "Navigation", comment: "Keyboard-shortcut section header: navigation commands"), items: [
            ("⌘P", String(localized: "Go to file", comment: "Shortcut description")),
            ("⌃⇥", String(localized: "Next tab", comment: "Shortcut description")),
            ("⌃⇧⇥", String(localized: "Previous tab", comment: "Shortcut description")),
        ]),
    ]

    private let rightColumn: [Group] = [
        Group(title: String(localized: "View", comment: "Keyboard-shortcut section header: view commands"), items: [
            ("⌘B", String(localized: "Toggle sidebar", comment: "Shortcut description")),
            ("⌘⇧.", String(localized: "Show all files", comment: "Shortcut description")),
            ("⌘⇧T", String(localized: "Toggle Table of Contents", comment: "Shortcut description")),
            ("⌘+/=", String(localized: "Increase font size", comment: "Shortcut description")),
            ("⌘-", String(localized: "Decrease font size", comment: "Shortcut description")),
            ("⌘0", String(localized: "Reset zoom", comment: "Shortcut description")),
            ("⌘⇧↩", String(localized: "Toggle full screen", comment: "Shortcut description")),
        ]),
        Group(title: String(localized: "Search", comment: "Keyboard-shortcut section header: search commands"), items: [
            ("⌘F", String(localized: "Find in file", comment: "Shortcut description")),
            ("⌘⇧F", String(localized: "Find in all files", comment: "Shortcut description")),
            ("⌘⌥F", String(localized: "Filter files in sidebar", comment: "Shortcut description")),
        ]),
        Group(title: String(localized: "General", comment: "Keyboard-shortcut section header: general commands"), items: [
            ("⌘,", String(localized: "Settings", comment: "Shortcut description")),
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
