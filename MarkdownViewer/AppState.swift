import SwiftUI
import UniformTypeIdentifiers
import WebKit

// MARK: - Data models

struct MarkdownFileItem: Identifiable, Hashable {
    let id: URL
    let url: URL
    let relativePath: String

    init(url: URL, relativePath: String) {
        self.id = url
        self.url = url
        self.relativePath = relativePath
    }
}

struct OpenFolder: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    var files: [MarkdownFileItem]

    static func == (lhs: OpenFolder, rhs: OpenFolder) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// MARK: - TOC Item

struct TOCItem: Identifiable {
    let id = UUID()
    let level: Int
    let text: String
    let slug: String

    static func extract(from markdown: String) -> [TOCItem] {
        let lines = markdown.components(separatedBy: .newlines)
        var results: [TOCItem] = []
        var inCodeBlock = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Track fenced code blocks (``` or ~~~)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                continue
            }
            guard !inCodeBlock else { continue }

            guard trimmed.hasPrefix("#"), !trimmed.hasPrefix("#!") else { continue }
            let hashes = trimmed.prefix(while: { $0 == "#" })
            let level = hashes.count
            guard level >= 1, level <= 6 else { continue }
            let rest = trimmed.dropFirst(level)
            // Must have a space after the hashes
            guard rest.hasPrefix(" ") else { continue }
            let text = rest.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }
            let slug = text.lowercased()
                .replacingOccurrences(of: "[^\\w\\s-]", with: "", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
                .replacingOccurrences(of: "-+", with: "-", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
            results.append(TOCItem(level: level, text: text, slug: slug))
        }
        return results
    }
}

// MARK: - App State

class AppState: ObservableObject {
    @Published var standaloneFiles: [MarkdownFileItem] = []
    @Published var openFolders: [OpenFolder] = []
    @Published var selectedFileURL: URL?
    @Published var selectedContent: String = ""
    @Published var backStack: [URL] = []
    @Published var forwardStack: [URL] = []
    @Published var focusFileSearch = false
    @Published var scrollToAnchor: String?
    @Published var tableOfContents: [TOCItem] = []
    weak var webView: WKWebView?

    func scrollToWebView(anchor: String) {
        let escaped = anchor.replacingOccurrences(of: "'", with: "\\'")
        webView?.evaluateJavaScript(
            "document.getElementById('\(escaped)')?.scrollIntoView({ behavior: 'smooth', block: 'start' })"
        ) { _, _ in }
    }

    static let defaultExcludedFolders = ".git, .svn, .hg, .DS_Store, .Spotlight-V100, .Trashes, node_modules, .next, bower_components, build, dist, .build, DerivedData, Pods, Carthage, __pycache__, .venv, venv, .tox, target, .gradle"

    @AppStorage("excludedFolders") private var excludedFoldersRaw: String = AppState.defaultExcludedFolders

    var excludedFolders: Set<String> {
        Set(excludedFoldersRaw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }

    var hasSidebarContent: Bool {
        !standaloneFiles.isEmpty || !openFolders.isEmpty
    }

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    private var isNavigatingHistory = false

    // MARK: - Lifecycle

    func startWatching() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.rescanAllFolders()
        }
    }

    // MARK: - Open handling

    func handleOpen(url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }

        if isDir.boolValue {
            openFolder(url)
        } else {
            openFile(url)
        }
    }

    func openFolder(_ url: URL) {
        _ = url.startAccessingSecurityScopedResource()

        guard !openFolders.contains(where: { $0.url == url }) else {
            if let first = openFolders.first(where: { $0.url == url })?.files.first {
                selectFile(first.url)
            }
            return
        }

        let files = scanMarkdownFiles(in: url)
        let folder = OpenFolder(id: url, url: url, name: url.lastPathComponent, files: files)
        openFolders.append(folder)

        if let initial = preferredInitialFile(from: files) {
            selectFile(initial.url)
        }
    }

    func openFile(_ url: URL) {
        if !standaloneFiles.contains(where: { $0.url == url }) {
            let item = MarkdownFileItem(url: url, relativePath: url.lastPathComponent)
            standaloneFiles.append(item)
        }
        selectFile(url)
    }

    // MARK: - Selection & Navigation

    func selectFile(_ url: URL) {
        if !isNavigatingHistory, let current = selectedFileURL, current != url {
            backStack.append(current)
            forwardStack.removeAll()
        }
        selectedFileURL = url
        loadFileContent(url)
        isNavigatingHistory = false
    }

    func goBack() {
        guard let prev = backStack.popLast() else { return }
        if let current = selectedFileURL {
            forwardStack.append(current)
        }
        isNavigatingHistory = true
        selectedFileURL = prev
        loadFileContent(prev)
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = selectedFileURL {
            backStack.append(current)
        }
        isNavigatingHistory = true
        selectedFileURL = next
        loadFileContent(next)
    }

    /// Pick the best file to show when opening a folder:
    /// 1. README file in the root
    /// 2. First file (a-z) in the root
    /// 3. First file overall
    private func preferredInitialFile(from files: [MarkdownFileItem]) -> MarkdownFileItem? {
        let rootFiles = files.filter { !$0.relativePath.contains("/") }

        // Prefer README
        if let readme = rootFiles.first(where: {
            $0.url.deletingPathExtension().lastPathComponent.lowercased() == "readme"
        }) {
            return readme
        }

        // First root-level file alphabetically
        if let first = rootFiles.first {
            return first
        }

        // Fallback to first file overall
        return files.first
    }

    func refreshCurrentFile() {
        guard let url = selectedFileURL else { return }
        loadFileContent(url)
    }

    private func loadFileContent(_ url: URL) {
        do {
            selectedContent = try String(contentsOf: url, encoding: .utf8)
        } catch {
            selectedContent = "> **Error:** Could not read file.\n>\n> `\(error.localizedDescription)`"
        }
        tableOfContents = TOCItem.extract(from: selectedContent)
    }

    // MARK: - Local link navigation

    func navigateToLocalMdFile(relativePath: String) {
        guard let currentFile = selectedFileURL else { return }
        let currentDir = currentFile.deletingLastPathComponent()
        let resolved = currentDir.appendingPathComponent(relativePath).standardized

        guard FileManager.default.fileExists(atPath: resolved.path) else { return }

        // Add to standalone if not already tracked
        let isTracked = standaloneFiles.contains { $0.url == resolved }
            || openFolders.contains { folder in folder.files.contains { $0.url == resolved } }

        if !isTracked {
            let item = MarkdownFileItem(url: resolved, relativePath: resolved.lastPathComponent)
            standaloneFiles.append(item)
        }
        selectFile(resolved)
    }

    // MARK: - Folder management

    func removeFolder(_ folder: OpenFolder) {
        openFolders.removeAll { $0.id == folder.id }
        if let selected = selectedFileURL,
           folder.files.contains(where: { $0.url == selected }) {
            selectedFileURL = nil
            selectedContent = ""
        }
    }

    func removeStandaloneFile(_ file: MarkdownFileItem) {
        standaloneFiles.removeAll { $0.id == file.id }
        if selectedFileURL == file.url {
            selectedFileURL = nil
            selectedContent = ""
        }
    }

    // MARK: - File scanning

    func rescanAllFolders() {
        for i in openFolders.indices {
            rescanFolder(at: i)
        }
    }

    func rescanFolder(_ folder: OpenFolder) {
        guard let i = openFolders.firstIndex(where: { $0.id == folder.id }) else { return }
        rescanFolder(at: i)
    }

    private func rescanFolder(at index: Int) {
        let folder = openFolders[index]
        let newFiles = scanMarkdownFiles(in: folder.url)
        openFolders[index].files = newFiles
    }

    private func scanMarkdownFiles(in folder: URL) -> [MarkdownFileItem] {
        var found: [MarkdownFileItem] = []
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: []
        ) else { return [] }

        let basePath = folder.path + "/"

        for case let fileURL as URL in enumerator {
            if excludedFolders.contains(fileURL.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }

            let ext = fileURL.pathExtension.lowercased()
            guard ["md", "markdown", "mdown", "mkd"].contains(ext) else { continue }

            let relative = fileURL.path.hasPrefix(basePath)
                ? String(fileURL.path.dropFirst(basePath.count))
                : fileURL.lastPathComponent
            found.append(MarkdownFileItem(url: fileURL, relativePath: relative))
        }

        return found.sorted {
            $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending
        }
    }

    // MARK: - Open panels

    func openFilePanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if let mdType = UTType(filenameExtension: "md") {
            panel.allowedContentTypes = [mdType]
        }
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            openFile(url)
        }
    }

    func openFolderPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            openFolder(url)
        }
    }
}
