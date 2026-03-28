import SwiftUI
import UniformTypeIdentifiers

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

// MARK: - App State

class AppState: ObservableObject {
    @Published var standaloneFiles: [MarkdownFileItem] = []
    @Published var openFolders: [OpenFolder] = []
    @Published var selectedFileURL: URL?
    @Published var selectedContent: String = ""
    static let defaultExcludedFolders = ".git, .svn, .hg, .DS_Store, .Spotlight-V100, .Trashes, node_modules, .next, bower_components, build, dist, .build, DerivedData, Pods, Carthage, __pycache__, .venv, venv, .tox, target, .gradle"

    @AppStorage("excludedFolders") private var excludedFoldersRaw: String = AppState.defaultExcludedFolders

    var excludedFolders: Set<String> {
        Set(excludedFoldersRaw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }

    /// Whether the sidebar should be visible (has any content)
    var hasSidebarContent: Bool {
        !standaloneFiles.isEmpty || !openFolders.isEmpty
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

        // Don't add the same folder twice
        guard !openFolders.contains(where: { $0.url == url }) else {
            // Already open — just select first file
            if let first = openFolders.first(where: { $0.url == url })?.files.first {
                selectFile(first.url)
            }
            return
        }

        let files = scanMarkdownFiles(in: url)
        let folder = OpenFolder(id: url, url: url, name: url.lastPathComponent, files: files)
        openFolders.append(folder)

        // Auto-select first file in the new folder
        if let first = files.first {
            selectFile(first.url)
        }
    }

    func openFile(_ url: URL) {
        // Don't add duplicates
        if !standaloneFiles.contains(where: { $0.url == url }) {
            let item = MarkdownFileItem(url: url, relativePath: url.lastPathComponent)
            standaloneFiles.append(item)
        }
        selectFile(url)
    }

    func selectFile(_ url: URL) {
        selectedFileURL = url
        do {
            selectedContent = try String(contentsOf: url, encoding: .utf8)
        } catch {
            selectedContent = "> **Error:** Could not read file.\n>\n> `\(error.localizedDescription)`"
        }
    }

    func removeFolder(_ folder: OpenFolder) {
        openFolders.removeAll { $0.id == folder.id }
        // If the selected file was in this folder, clear selection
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
