import SwiftUI
import UniformTypeIdentifiers

// MARK: - Sidebar

struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var favoritesStore: FavoritesStore
    @State private var searchText = ""
    @FocusState private var isFileSearchFocused: Bool

    /// Custom binding so selectFile is called BEFORE selectedFileURL changes,
    /// allowing navigation history to capture the previous file.
    private var selectionBinding: Binding<URL?> {
        Binding(
            get: { appState.selectedFileURL },
            set: { newURL in
                guard let url = newURL else { return }
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue {
                    if appState.hasUnsavedChanges && appState.viewMode != .preview {
                        appState.selectFileWithUnsavedCheck(url)
                    } else {
                        appState.selectFile(url)
                    }
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // File search + sort at top of sidebar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                TextField("Filter files...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .focused($isFileSearchFocused)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                }

                Menu {
                    ForEach(SortOrder.allCases, id: \.self) { order in
                        Button {
                            appState.sortOrder = order
                        } label: {
                            HStack {
                                Image(systemName: order.icon)
                                Text(order.label)
                                if appState.sortOrder == order {
                                    Spacer()
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 20)
                .help("Sort order")
            }
            .padding(8)

            Divider()

            List(selection: selectionBinding) {
                // Favorites section
                if !favoriteFileItems.isEmpty && searchText.isEmpty {
                    Section {
                        ForEach(favoriteFileItems) { file in
                            FavoriteFileRow(file: file)
                                .tag(file.url)
                                .contextMenu {
                                    Button("Remove from Favorites") {
                                        favoritesStore.removeFavorite(file.url)
                                    }
                                }
                        }
                    } header: {
                        SectionHeader(title: "Favorites", icon: "star.fill", count: favoriteFileItems.count)
                    }
                }

                // Recents section
                if !recentFileItems.isEmpty && searchText.isEmpty {
                    Section {
                        ForEach(recentFileItems) { file in
                            Button {
                                if appState.hasUnsavedChanges && appState.viewMode != .preview {
                                    appState.selectFileWithUnsavedCheck(file.url, addToRecents: false)
                                } else {
                                    appState.selectFile(file.url, addToRecents: false)
                                }
                            } label: {
                                FileRow(name: file.url.deletingPathExtension().lastPathComponent, ext: file.url.pathExtension)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(appState.selectedFileURL == file.url ? Color.accentColor.opacity(0.15) : Color.clear)
                            .contextMenu {
                                favoriteContextMenuItem(for: file.url)
                            }
                        }
                    } header: {
                        SectionHeader(title: "Recents", icon: "clock", count: recentFileItems.count)
                    }
                }

                if !filteredStandaloneFiles.isEmpty {
                    Section {
                        ForEach(sortedFiles(filteredStandaloneFiles)) { file in
                            FileRow(name: file.url.deletingPathExtension().lastPathComponent, ext: file.url.pathExtension, searchQuery: searchText)
                                .tag(file.url)
                                .contextMenu {
                                    favoriteContextMenuItem(for: file.url)
                                    Button("Remove") { appState.removeStandaloneFile(file) }
                                }
                        }
                    } header: {
                        SectionHeader(title: "Files", icon: "doc.text", count: filteredStandaloneFiles.count)
                    }
                }

                ForEach(filteredFolders) { folder in
                    FolderTreeView(folder: folder, searchText: searchText)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
        }
        .background(Color(.windowBackgroundColor).overlay(Color.primary.opacity(0.04)))
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleFileDrop(providers, appState: appState)
            return true
        }
        .onChange(of: appState.focusFileSearch) { focused in
            if focused {
                isFileSearchFocused = true
                appState.focusFileSearch = false
            }
        }
    }

    // MARK: - Sorted files helper

    private func sortedFiles(_ files: [MarkdownFileItem]) -> [MarkdownFileItem] {
        switch appState.sortOrder {
        case .nameAscending:
            return files.sorted { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending }
        case .nameDescending:
            return files.sorted { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedDescending }
        case .dateNewest:
            return files.sorted { ($0.modificationDate ?? .distantPast) > ($1.modificationDate ?? .distantPast) }
        case .dateOldest:
            return files.sorted { ($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast) }
        }
    }

    // MARK: - Recent file items

    private var recentFileItems: [MarkdownFileItem] {
        appState.recentFiles.compactMap { url in
            // Check standalone files
            if let item = appState.standaloneFiles.first(where: { $0.url == url }) {
                return item
            }
            // Check folder files
            for folder in appState.openFolders {
                if let item = folder.files.first(where: { $0.url == url }) {
                    return item
                }
            }
            return nil
        }
    }

    // MARK: - Filtered content

    private var filteredStandaloneFiles: [MarkdownFileItem] {
        guard !searchText.isEmpty else { return appState.standaloneFiles }
        return appState.standaloneFiles.filter {
            $0.relativePath.localizedCaseInsensitiveContains(searchText)
            || $0.url.path.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredFolders: [OpenFolder] {
        guard !searchText.isEmpty else { return appState.openFolders }
        return appState.openFolders.compactMap { folder in
            let filtered = folder.files.filter {
                $0.relativePath.localizedCaseInsensitiveContains(searchText)
                || $0.url.path.localizedCaseInsensitiveContains(searchText)
            }
            guard !filtered.isEmpty else { return nil }
            var copy = folder
            copy.files = filtered
            return copy
        }
    }

    // MARK: - Favorites helpers

    private var favoriteFileItems: [MarkdownFileItem] {
        favoritesStore.favorites.compactMap { url in
            // Check standalone files
            if let item = appState.standaloneFiles.first(where: { $0.url == url }) {
                return item
            }
            // Check folder files
            for folder in appState.openFolders {
                if let item = folder.files.first(where: { $0.url == url }) {
                    return item
                }
            }
            return nil
        }
    }

    @ViewBuilder
    private func favoriteContextMenuItem(for url: URL) -> some View {
        if favoritesStore.isFavorite(url) {
            Button("Remove from Favorites") {
                favoritesStore.removeFavorite(url)
            }
        } else {
            Button("Add to Favorites") {
                favoritesStore.toggle(url)
            }
        }
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    let icon: String
    let count: Int

    var body: some View {
        HStack {
            Label(title, systemImage: icon)
            Spacer()
            Text("\(count)")
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(.secondary.opacity(0.15))
                .clipShape(Capsule())
        }
    }
}

// MARK: - Favorite File Row

struct FavoriteFileRow: View {
    let file: MarkdownFileItem

    private var parentFolderName: String {
        file.url.deletingLastPathComponent().lastPathComponent
    }

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Image(systemName: "doc.text")
                    .font(.system(size: 14))
                    .foregroundStyle(.blue)
                    .frame(width: 20)
                Image(systemName: "star.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(.yellow)
                    .offset(x: 7, y: -6)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(file.url.deletingPathExtension().lastPathComponent)
                    .font(.body)
                    .lineLimit(1)
                Text(parentFolderName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 1)
    }
}

// MARK: - File Row

struct FileRow: View {
    let name: String
    let ext: String
    var searchQuery: String = ""

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 14))
                .foregroundStyle(.blue)
                .frame(width: 20)
            highlightedName
                .font(.body)
                .lineLimit(1)
            Text(".\(ext)")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 1)
    }

    @ViewBuilder
    private var highlightedName: some View {
        if searchQuery.isEmpty {
            Text(name)
        } else {
            Text(highlightedAttributedString(name, query: searchQuery))
        }
    }
}

// MARK: - Search Highlight Helper

/// Build an `AttributedString` where all case-insensitive occurrences of `query` are bold + accent colored.
func highlightedAttributedString(_ text: String, query: String) -> AttributedString {
    var result = AttributedString(text)
    let lowerText = text.lowercased()
    let lowerQuery = query.lowercased()

    guard !lowerQuery.isEmpty else { return result }

    var searchStart = lowerText.startIndex
    while searchStart < lowerText.endIndex,
          let range = lowerText.range(of: lowerQuery, range: searchStart..<lowerText.endIndex) {
        // Convert String range to AttributedString range
        if let attrStart = AttributedString.Index(range.lowerBound, within: result),
           let attrEnd = AttributedString.Index(range.upperBound, within: result) {
            result[attrStart..<attrEnd].font = .body.bold()
            result[attrStart..<attrEnd].foregroundColor = .accentColor
        }
        searchStart = range.upperBound
    }

    return result
}
