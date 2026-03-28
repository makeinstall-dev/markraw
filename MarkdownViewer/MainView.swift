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

                Text("Markdown Viewer")
                    .font(.system(size: 28, weight: .semibold))
            }

            Spacer().frame(height: 32)

            // Action cards
            HStack(spacing: 16) {
                WelcomeCard(
                    icon: "doc.text",
                    title: "Open File",
                    subtitle: "Preview a Markdown file",
                    shortcut: "Cmd + O"
                ) {
                    appState.openFilePanel()
                }

                WelcomeCard(
                    icon: "folder",
                    title: "Open Folder",
                    subtitle: "Browse all .md files",
                    shortcut: "Cmd + Shift + O"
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
                WelcomeHint(key: "Cmd + ,", label: "Settings")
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
    let title: String
    let subtitle: String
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
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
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
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Text(key)
                .font(.system(.caption2, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 3))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Browser View (sidebar + detail)

struct BrowserView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    @State private var searchInFileQuery = ""
    @AppStorage("showTOC") private var showTOC = true

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 260, max: 400)
        } detail: {
            if appState.selectedFileURL != nil {
                HStack(spacing: 0) {
                    MarkdownPreviewView(themeColors: themeColors, searchQuery: searchInFileQuery)

                    if showTOC && !appState.tableOfContents.isEmpty {
                        Divider()
                        TOCView()
                            .frame(minWidth: 180, idealWidth: 250, maxWidth: 350)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: showTOC)
                .animation(.easeInOut(duration: 0.2), value: appState.tableOfContents.isEmpty)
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

                Button { showTOC.toggle() } label: {
                    Image(systemName: "list.bullet.indent")
                }
                .help("Toggle Table of Contents")
            }
        }
    }
}

// MARK: - Table of Contents

struct TOCView: View {
    @EnvironmentObject var appState: AppState

    private var minLevel: Int {
        appState.tableOfContents.map(\.level).min() ?? 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("On This Page")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .textCase(.uppercase)
                    .tracking(0.5)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 6)

            Divider()
                .padding(.horizontal, 12)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(appState.tableOfContents) { item in
                        TOCRow(item: item, minLevel: minLevel) {
                            appState.scrollToAnchor = item.slug
                        }
                    }
                }
                .padding(.vertical, 6)
            }
        }
    }
}

struct TOCRow: View {
    let item: TOCItem
    let minLevel: Int
    let action: () -> Void
    @State private var isHovered = false

    private var indent: CGFloat {
        CGFloat(item.level - minLevel) * 14
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if item.level > minLevel {
                    Circle()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 3, height: 3)
                }
                Text(item.text)
                    .font(.system(size: 12, weight: item.level <= minLevel ? .medium : .regular))
                    .foregroundStyle(item.level <= minLevel ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .padding(.horizontal, 10)
            .padding(.leading, indent)
            .background(isHovered ? Color.primary.opacity(0.06) : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .onHover { isHovered = $0 }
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
                appState.rescanFolder(folder)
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
    @AppStorage("contentMaxWidth") private var contentMaxWidth: Double = 980
    @AppStorage("imageMaxWidth") private var imageMaxWidth: Double = 100

    var body: some View {
        MarkdownWebView(
            markdown: appState.selectedContent,
            themeColors: themeColors,
            searchQuery: searchQuery,
            currentFileURL: appState.selectedFileURL,
            contentMaxWidth: contentMaxWidth,
            imageMaxWidth: imageMaxWidth,
            onLocalMdLink: { relativePath in
                appState.navigateToLocalMdFile(relativePath: relativePath)
            },
            onWebViewReady: { webView in
                appState.webView = webView
            }
        )
        .onChange(of: appState.scrollToAnchor) { anchor in
            guard let anchor, !anchor.isEmpty else { return }
            appState.scrollToWebView(anchor: anchor)
            DispatchQueue.main.async { appState.scrollToAnchor = nil }
        }
    }
}
