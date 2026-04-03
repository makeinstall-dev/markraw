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
                FileTreeNode(id: file.url.absoluteString, name: file.url.lastPathComponent, fileURL: file.url, children: nil, modificationDate: file.modificationDate)
            }
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            RecursiveTreeView(nodes: tree, searchText: searchText)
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
            .if_available_selectionDisabled()
        }
        .contextMenu {
            Button("Refresh") {
                appState.rescanFolder(folder)
            }
            Divider()
            Button("Remove Folder") { appState.removeFolder(folder) }
        }
    }
}

// MARK: - Recursive Tree View (clickable folders at every level)

struct RecursiveTreeView: View {
    @EnvironmentObject var favoritesStore: FavoritesStore
    let nodes: [FileTreeNode]
    var searchText: String = ""

    var body: some View {
        ForEach(nodes) { node in
            if let url = node.fileURL {
                FileRow(
                    name: URL(fileURLWithPath: node.name).deletingPathExtension().lastPathComponent,
                    ext: URL(fileURLWithPath: node.name).pathExtension,
                    searchQuery: searchText
                )
                .tag(url)
                .contextMenu {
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
                }
            } else if node.children != nil {
                SubfolderTreeView(node: node, searchText: searchText)
            }
        }
    }
}

struct SubfolderTreeView: View {
    let node: FileTreeNode
    var searchText: String = ""
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            RecursiveTreeView(nodes: node.children ?? [], searchText: searchText)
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
            .if_available_selectionDisabled()
        }
    }
}
