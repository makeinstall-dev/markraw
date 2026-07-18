// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Folder Reorder Sheet

/// Drag-to-reorder for the root folders, in a sheet with a *flat* List.
/// In-place reorder in the sidebar isn't possible: a macOS `List` supports
/// `.onMove` only on flat lists, never on hierarchical (DisclosureGroup)
/// content, and per-row drop delegates don't fire inside `List` either.
struct FolderReorderView: View {
    @EnvironmentObject var appState: AppState

    private static let rowHeight: CGFloat = 46

    /// Fit the list to the folder count so short lists don't leave a large
    /// empty area; clamp so the sheet stays usable with many folders.
    private var listHeight: CGFloat {
        let visibleRows = min(max(CGFloat(appState.openFolders.count), 3), 12)
        return visibleRows * Self.rowHeight + 16
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Reorder Folders")
                    .font(.headline)
                Text("Drag folders to change their order in the sidebar.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)

            Divider()

            List {
                ForEach(appState.openFolders) { folder in
                    // Pin each row to exactly rowHeight (the default list row
                    // insets add extra vertical space, which breaks the
                    // fit-to-content height and clips the last row).
                    FolderReorderRow(folder: folder)
                        .frame(height: Self.rowHeight)
                        .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12))
                }
                .onMove { source, destination in
                    appState.moveFolder(fromOffsets: source, toOffset: destination)
                }
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
            .frame(height: listHeight)

            Divider()

            HStack {
                Spacer()
                Button("Done") { appState.showFolderReorder = false }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 440)
    }
}

private struct FolderReorderRow: View {
    let folder: OpenFolder

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
            Image(systemName: "folder.fill")
                .foregroundStyle(.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.name)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text((folder.url.path as NSString).abbreviatingWithTildeInPath)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            Text("\(folder.files.count)")
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(.secondary.opacity(0.15))
                .clipShape(Capsule())
        }
        .contentShape(Rectangle())
    }
}
