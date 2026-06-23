// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UniformTypeIdentifiers

// MARK: - Welcome View

struct WelcomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // App icon + title
            VStack(spacing: 16) {
                if let icon = NSApp.applicationIconImage {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 80, height: 80)
                } else {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 56))
                        .foregroundStyle(.secondary)
                }

                Text("Markraw")
                    .font(.system(size: 28, weight: .semibold))
            }

            Spacer().frame(height: 32)

            // Action cards
            HStack(spacing: 16) {
                WelcomeCard(
                    icon: "doc.text",
                    title: "Open File",
                    subtitle: "Preview a Markdown file",
                    shortcut: "⌘ O"
                ) {
                    appState.openFilePanel()
                }

                WelcomeCard(
                    icon: "folder",
                    title: "Open Folder",
                    subtitle: "Browse all .md files",
                    shortcut: "⌘ ⇧ O"
                ) {
                    appState.openFolderPanel()
                }
            }
            .frame(maxWidth: 420)

            Spacer().frame(height: 24)

            // Drop zone hint
            VStack(spacing: 8) {
                Image(systemName: "arrow.down.doc")
                    .font(.title3)
                    .foregroundStyle(.tertiary)
                Text("or drag and drop files here")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            // Keyboard hints
            HStack(spacing: 24) {
                WelcomeHint(key: "⌘ ,", label: "Settings")
                WelcomeHint(key: "Space", label: "QuickLook in Finder")
            }
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8]))
                .foregroundColor(isDropTargeted ? .accentColor : .clear)
                .padding(8)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers, appState: appState)
            return true
        }
    }
}

struct WelcomeCard: View {
    let icon: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let shortcut: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 28))
                    .foregroundColor(.accentColor)
                    .frame(height: 32)
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(shortcut)
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(isHovered ? Color.accentColor.opacity(0.08) : Color(.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isHovered ? Color.accentColor.opacity(0.3) : .primary.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

struct WelcomeHint: View {
    let key: String
    let label: LocalizedStringKey

    var body: some View {
        HStack(spacing: 6) {
            Text(key)
                .font(.system(.callout, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 4))
            Text(label)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }
}
