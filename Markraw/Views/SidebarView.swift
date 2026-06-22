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
                    appState.selectFile(url)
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
                TextField("Filter files (⌘ ⌥ F)", text: $searchText)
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
                    .help("Clear filter")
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
                .help("Sort files")

                Button {
                    appState.showAllFiles.toggle()
                    appState.rescanAllFolders()
                } label: {
                    Image(systemName: appState.showAllFiles ? "eye.fill" : "eye")
                        .foregroundStyle(appState.showAllFiles ? .primary : .secondary)
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .frame(width: 20)
                .help(appState.showAllFiles ? "Show markdown files only" : "Show all files")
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
                                    Button("Reveal in Finder") {
                                        NSWorkspace.shared.activateFileViewerSelecting([file.url])
                                    }
                                }
                        }
                    } header: {
                        SectionHeader(title: "Favorites", count: favoriteFileItems.count)
                    }
                }


                if !filteredStandaloneFiles.isEmpty {
                    Section {
                        ForEach(sortedFiles(filteredStandaloneFiles)) { file in
                            FileRow(name: file.url.deletingPathExtension().lastPathComponent, ext: file.url.pathExtension, searchQuery: searchText)
                                .tag(file.url)
                                .contextMenu {
                                    fileContextMenu(for: file.url, isStandalone: true)
                                }
                        }
                    } header: {
                        SectionHeader(title: "Files", count: filteredStandaloneFiles.count)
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
        // Switching to the Explorer panel mounts this view fresh with
        // focusFileSearch already true, so .onChange never fires — handle that
        // case in .onAppear. Both defer the focus so the field is ready first.
        .onAppear {
            if appState.focusFileSearch { requestFilterFocus() }
        }
        .onChange(of: appState.focusFileSearch) { focused in
            if focused { requestFilterFocus() }
        }
    }

    /// Focus the filter field on the next runloop tick and clear the request
    /// flag. Deferring lets a just-mounted field become focusable first.
    private func requestFilterFocus() {
        DispatchQueue.main.async {
            isFileSearchFocused = true
            appState.focusFileSearch = false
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

    // MARK: - Filtered content

    private var filteredStandaloneFiles: [MarkdownFileItem] {
        guard !searchText.isEmpty else { return appState.standaloneFiles }
        return appState.standaloneFiles.filter {
            $0.isMarkdown && (
                $0.relativePath.localizedCaseInsensitiveContains(searchText)
                || $0.url.path.localizedCaseInsensitiveContains(searchText)
            )
        }
    }

    private var filteredFolders: [OpenFolder] {
        guard !searchText.isEmpty else { return appState.openFolders }
        return appState.openFolders.compactMap { folder in
            let filtered = folder.files.filter {
                $0.isMarkdown && (
                    $0.relativePath.localizedCaseInsensitiveContains(searchText)
                    || $0.url.path.localizedCaseInsensitiveContains(searchText)
                )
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

    @ViewBuilder
    private func fileContextMenu(for url: URL, isStandalone: Bool = false) -> some View {
        favoriteContextMenuItem(for: url)
        Button("Reveal in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
        if isStandalone {
            Divider()
            Button("Remove") { appState.removeStandaloneFile(MarkdownFileItem(url: url, relativePath: url.lastPathComponent)) }
        }
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    var count: Int = 0

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if count > 0 {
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
    var isMarkdown: Bool = true
    var searchQuery: String = ""

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isMarkdown ? "doc.text" : "doc")
                .font(.system(size: 14))
                .foregroundStyle(isMarkdown ? .blue : .secondary)
                .frame(width: 20)
            highlightedName
                .font(.body)
                .lineLimit(1)
            Text(".\(ext)")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .opacity(isMarkdown ? 1.0 : 0.5)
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
