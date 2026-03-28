import SwiftUI
import UniformTypeIdentifiers

// MARK: - Helpers

extension View {
    @ViewBuilder
    func if_available_selectionDisabled() -> some View {
        if #available(macOS 14.0, *) {
            self.selectionDisabled()
        } else {
            self
        }
    }
}

// MARK: - Drop handling

private let validMarkdownExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

func handleFileDrop(_ providers: [NSItemProvider], appState: AppState) {
    for provider in providers {
        provider.loadObject(ofClass: NSURL.self) { reading, _ in
            guard let url = reading as? URL else { return }
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }
            let isValid = isDir.boolValue || validMarkdownExtensions.contains(url.pathExtension.lowercased())
            guard isValid else { return }
            DispatchQueue.main.async {
                appState.handleOpen(url: url)
            }
        }
    }
}

// MARK: - Main View

struct MainView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var systemColorScheme
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.auto.rawValue
    @AppStorage("markdownTheme") private var markdownThemeRaw: String = MarkdownTheme.auto.rawValue

    private var appTheme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .auto }
    private var markdownTheme: MarkdownTheme { MarkdownTheme(rawValue: markdownThemeRaw) ?? .auto }

    private var appIsDark: Bool {
        switch appTheme {
        case .light: return false
        case .dark: return true
        case .auto: return systemColorScheme == .dark
        }
    }

    var resolvedMarkdownTheme: MarkdownTheme {
        markdownTheme.resolved(appIsDark: appIsDark)
    }

    var body: some View {
        Group {
            if appState.hasSidebarContent {
                BrowserView(themeColors: resolvedMarkdownTheme.colors)
            } else {
                WelcomeView()
            }
        }
        .preferredColorScheme(appTheme.colorScheme)
        .frame(minWidth: 600, minHeight: 450)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleFileDrop(providers, appState: appState)
            return true
        }
    }
}

// MARK: - Welcome View

struct WelcomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)

            Text("Markdown Viewer")
                .font(.largeTitle)
                .fontWeight(.semibold)

            Text("Open a Markdown file or folder to get started,\nor drag and drop here.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            HStack(spacing: 16) {
                Button("Open File...") { appState.openFilePanel() }
                Button("Open Folder...") { appState.openFolderPanel() }
            }
            .controlSize(.large)

            Text("Tip: `open -a \"Markdown Viewer\" /path` from the terminal")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(40)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8]))
                .foregroundStyle(isDropTargeted ? .blue : .clear)
                .padding(16)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers, appState: appState)
            return true
        }
    }
}

// MARK: - Browser View (sidebar + detail)

struct BrowserView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    @State private var searchInFileQuery = ""

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 260, max: 400)
        } detail: {
            if appState.selectedFileURL != nil {
                MarkdownPreviewView(themeColors: themeColors, searchQuery: searchInFileQuery)
            } else {
                Text("Select a file from the sidebar")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { appState.goBack() } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!appState.canGoBack)
                .help("Back (Cmd+[)")

                Button { appState.goForward() } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!appState.canGoForward)
                .help("Forward (Cmd+])")

                Button { appState.refreshCurrentFile() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh (Cmd+R)")
                .disabled(appState.selectedFileURL == nil)
            }

            ToolbarItemGroup(placement: .automatic) {
                SearchInFileField(query: $searchInFileQuery)
            }
        }
    }
}

// MARK: - Search in File (toolbar field)

struct SearchInFileField: View {
    @Binding var query: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search in file", text: $query)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onExitCommand { query = ""; isFocused = false }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(width: 200)
        .background(Color(.textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(isFocused ? Color.accentColor.opacity(0.8) : Color.primary.opacity(0.15), lineWidth: 1)
        )
    }
}

// MARK: - File Tree Node

struct FileTreeNode: Identifiable, Hashable {
    let id: String
    let name: String
    let fileURL: URL?
    let children: [FileTreeNode]?

    var isDirectory: Bool { children != nil }

    /// Total number of files in this node (recursive)
    var fileCount: Int {
        if children == nil { return 1 }
        return children?.reduce(0) { $0 + $1.fileCount } ?? 0
    }

    static func buildTree(from files: [MarkdownFileItem]) -> [FileTreeNode] {
        var rootFiles: [FileTreeNode] = []
        var dirMap: [String: [MarkdownFileItem]] = [:]

        for file in files {
            let components = file.relativePath.split(separator: "/")
            if components.count == 1 {
                rootFiles.append(FileTreeNode(
                    id: file.url.absoluteString,
                    name: file.url.lastPathComponent,
                    fileURL: file.url,
                    children: nil
                ))
            } else {
                let dir = String(components[0])
                dirMap[dir, default: []].append(MarkdownFileItem(
                    url: file.url,
                    relativePath: components.dropFirst().joined(separator: "/")
                ))
            }
        }

        var dirNodes: [FileTreeNode] = dirMap.keys.sorted().map { dirName in
            let subtree = buildTree(from: dirMap[dirName]!)
            return FileTreeNode(
                id: "dir-" + dirName + "-" + files.hashValue.description,
                name: dirName,
                fileURL: nil,
                children: subtree
            )
        }

        let sortedFiles = rootFiles.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        dirNodes.append(contentsOf: sortedFiles)
        return dirNodes
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    @EnvironmentObject var appState: AppState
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
            // File search at top of sidebar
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
            }
            .padding(8)

            Divider()

            List(selection: selectionBinding) {
                if !filteredStandaloneFiles.isEmpty {
                    Section {
                        ForEach(filteredStandaloneFiles) { file in
                            FileRow(name: file.url.deletingPathExtension().lastPathComponent, ext: file.url.pathExtension)
                                .tag(file.url)
                                .contextMenu {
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
        }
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

    private var filteredStandaloneFiles: [MarkdownFileItem] {
        guard !searchText.isEmpty else { return appState.standaloneFiles }
        return appState.standaloneFiles.filter {
            $0.relativePath.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var filteredFolders: [OpenFolder] {
        guard !searchText.isEmpty else { return appState.openFolders }
        return appState.openFolders.compactMap { folder in
            let filtered = folder.files.filter {
                $0.relativePath.localizedCaseInsensitiveContains(searchText)
            }
            guard !filtered.isEmpty else { return nil }
            var copy = folder
            copy.files = filtered
            return copy
        }
    }
}

// MARK: - Folder Tree View

struct FolderTreeView: View {
    @EnvironmentObject var appState: AppState
    let folder: OpenFolder
    let searchText: String
    @State private var isExpanded = true

    private var tree: [FileTreeNode] {
        searchText.isEmpty
            ? FileTreeNode.buildTree(from: folder.files)
            : folder.files.map { file in
                FileTreeNode(id: file.url.absoluteString, name: file.url.lastPathComponent, fileURL: file.url, children: nil)
            }
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            RecursiveTreeView(nodes: tree)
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
                appState.rescanAllFolders()
            }
            Divider()
            Button("Remove Folder") { appState.removeFolder(folder) }
        }
    }
}

// MARK: - Recursive Tree View (clickable folders at every level)

struct RecursiveTreeView: View {
    let nodes: [FileTreeNode]

    var body: some View {
        ForEach(nodes) { node in
            if let url = node.fileURL {
                FileRow(
                    name: URL(fileURLWithPath: node.name).deletingPathExtension().lastPathComponent,
                    ext: URL(fileURLWithPath: node.name).pathExtension
                )
                .tag(url)
            } else if node.children != nil {
                SubfolderTreeView(node: node)
            }
        }
    }
}

struct SubfolderTreeView: View {
    let node: FileTreeNode
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            RecursiveTreeView(nodes: node.children ?? [])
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

// MARK: - File Row

struct FileRow: View {
    let name: String
    let ext: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 14))
                .foregroundStyle(.blue)
                .frame(width: 20)
            Text(name)
                .font(.body)
                .lineLimit(1)
            Text(".\(ext)")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 1)
    }
}

// MARK: - Preview

struct MarkdownPreviewView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    let searchQuery: String

    var body: some View {
        MarkdownWebView(
            markdown: appState.selectedContent,
            themeColors: themeColors,
            searchQuery: searchQuery,
            currentFileURL: appState.selectedFileURL,
            onLocalMdLink: { relativePath in
                appState.navigateToLocalMdFile(relativePath: relativePath)
            }
        )
    }
}
