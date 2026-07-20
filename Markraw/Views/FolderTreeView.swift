// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Folder Tree View

struct FolderTreeView: View {
    @EnvironmentObject var appState: AppState
    let folder: OpenFolder
    let searchText: String
    @State private var isExpanded = true

    private var tree: [FileTreeNode] {
        searchText.isEmpty
            ? FileTreeNode.buildTree(from: folder.files, parentPath: folder.url.path, sortOrder: appState.sortOrder)
            : folder.files.map { file in
                FileTreeNode(id: file.url.absoluteString, name: file.url.lastPathComponent, fileURL: file.url, children: nil, modificationDate: file.modificationDate, isMarkdown: file.isMarkdown)
            }
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            RecursiveTreeView(nodes: tree, rootURL: folder.url, searchText: searchText)
        } label: {
            HStack {
                Label(folder.name, systemImage: "folder.fill")
                    .font(.body)
                Spacer()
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
            .onTapGesture { isExpanded.toggle() }
            // Scope to the label only — attaching to the DisclosureGroup makes
            // this menu cover the child file rows and shadow their own menus.
            .contextMenu {
                Button("New File...") { appState.createFileInFolder(directory: folder.url) }
                Button("New Folder...") { appState.createSubfolder(in: folder.url) }
                Divider()
                Button("Rename Folder...") { appState.renameFolder(at: folder.url) }
                Divider()
                Button("Move Up") { appState.moveFolderUp(folder) }
                    .disabled(appState.folderIndex(of: folder) == 0)
                Button("Move Down") { appState.moveFolderDown(folder) }
                    .disabled(appState.folderIndex(of: folder) == appState.openFolders.count - 1)
                Button("Reorder Folders...") { appState.showFolderReorder = true }
                    .disabled(appState.openFolders.count < 2)
                Divider()
                Button("Refresh") { appState.rescanFolder(folder) }
                Divider()
                Button("Close Folder") { appState.removeFolder(folder) }
                Button("Delete Folder...", role: .destructive) { appState.deleteFolder(at: folder.url) }
            }
            .if_available_selectionDisabled()
        }
    }
}

// MARK: - Recursive Tree View (clickable folders at every level)

struct RecursiveTreeView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var favoritesStore: FavoritesStore
    let nodes: [FileTreeNode]
    let rootURL: URL
    var searchText: String = ""

    var body: some View {
        ForEach(nodes) { node in
            if let url = node.fileURL {
                if node.isMarkdown {
                    FileRow(
                        name: URL(fileURLWithPath: node.name).deletingPathExtension().lastPathComponent,
                        ext: URL(fileURLWithPath: node.name).pathExtension,
                        searchQuery: searchText
                    )
                    .tag(url)
                    .contextMenu {
                        Button("Rename...") { appState.renameFile(at: url) }
                        if favoritesStore.isFavorite(url) {
                            Button("Remove from Favorites") {
                                favoritesStore.removeFavorite(url)
                            }
                        } else {
                            Button("Add to Favorites") {
                                favoritesStore.toggle(url)
                            }
                        }
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                        Divider()
                        Button("Delete...", role: .destructive) { appState.deleteFile(at: url) }
                    }
                } else {
                    // Non-markdown file: faded, not selectable
                    FileRow(
                        name: URL(fileURLWithPath: node.name).deletingPathExtension().lastPathComponent,
                        ext: URL(fileURLWithPath: node.name).pathExtension,
                        isMarkdown: false
                    )
                    .if_available_selectionDisabled()
                }
            } else if node.children != nil {
                SubfolderTreeView(node: node, rootURL: rootURL, searchText: searchText)
            }
        }
    }
}

struct SubfolderTreeView: View {
    @EnvironmentObject var appState: AppState
    let node: FileTreeNode
    let rootURL: URL
    var searchText: String = ""
    @State private var isExpanded = false

    /// Resolve the full path for this subfolder from the node ID
    private var directoryURL: URL {
        // node.id is the full path like "/Users/.../project/docs/api"
        URL(fileURLWithPath: node.id)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            RecursiveTreeView(nodes: node.children ?? [], rootURL: rootURL, searchText: searchText)
        } label: {
            HStack {
                Label(node.name, systemImage: "folder")
                    .font(.body)
                Spacer()
                Text("\(node.fileCount)")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
            .onTapGesture { isExpanded.toggle() }
            // Scope to the label only (see FolderTreeView) so this menu doesn't
            // shadow the favorites menu on child file rows.
            .contextMenu {
                Button("New File...") { appState.createFileInFolder(directory: directoryURL) }
                Button("New Folder...") { appState.createSubfolder(in: directoryURL) }
                Divider()
                Button("Rename Folder...") { appState.renameFolder(at: directoryURL) }
                Divider()
                Button("Delete Folder...", role: .destructive) { appState.deleteFolder(at: directoryURL) }
            }
            .if_available_selectionDisabled()
        }
    }
}
