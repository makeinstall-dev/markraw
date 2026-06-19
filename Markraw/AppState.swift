import SwiftUI
import UniformTypeIdentifiers
import WebKit
import Combine
import CoreServices

// MARK: - Data models

struct MarkdownFileItem: Identifiable, Hashable {
    let id: URL
    let url: URL
    let relativePath: String
    let modificationDate: Date?
    let isMarkdown: Bool

    init(url: URL, relativePath: String, modificationDate: Date? = nil, isMarkdown: Bool = true) {
        self.id = url
        self.url = url
        self.relativePath = relativePath
        self.modificationDate = modificationDate
        self.isMarkdown = isMarkdown
    }
}

struct OpenFolder: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    var files: [MarkdownFileItem]

    static func == (lhs: OpenFolder, rhs: OpenFolder) -> Bool {
        lhs.id == rhs.id && lhs.files == rhs.files
    }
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
            let slug = TOCItem.slugify(text)
            results.append(TOCItem(level: level, text: text, slug: slug))
        }
        return results
    }

    static func slugify(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "[^\\w\\s-]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
            .replacingOccurrences(of: "-+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }
}

// MARK: - App State

class AppState: ObservableObject {
    /// Injected seams so file IO, AppKit dialogs, and settings can be faked in tests.
    private let fs: FileSystemClient
    private let dialogs: DialogService
    let settings: SettingsStore
    private var settingsObserver: AnyCancellable?

    init(fileSystem: FileSystemClient = LiveFileSystem(),
         dialogs: DialogService = LiveDialogService(),
         settings: SettingsStore = SettingsStore()) {
        self.fs = fileSystem
        self.dialogs = dialogs
        self.settings = settings
        // Re-publish settings changes so views observing AppState update.
        settingsObserver = settings.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    @Published var standaloneFiles: [MarkdownFileItem] = []
    @Published var openFolders: [OpenFolder] = []
    @Published var focusFileSearch = false
    @Published var showCommandPalette = false
    @Published var activeSidebarPanel: SidebarPanel = .explorer
    @Published var isSidebarVisible = true
    var showAllFiles: Bool {
        get { settings.showAllFiles }
        set { settings.showAllFiles = newValue }
    }
    @Published var viewMode: ViewMode = .preview
    @Published var showUnsavedAlert = false
    @Published var showCloseTabAlert = false
    var pendingFileURL: URL?
    var pendingCloseTab: TabState?

    /// Per-tab unsaved state: compares active tab's content with what's on disk
    var hasUnsavedChanges: Bool {
        guard let tab = activeTab else { return false }
        return tab.content != tab.contentOnDisk
    }

    // MARK: - Tab Management

    @Published var tabs: [TabState] = []
    @Published var activeTabID: UUID?

    private var tabObservers: [UUID: AnyCancellable] = [:]

    var activeTab: TabState? {
        guard let id = activeTabID else { return nil }
        return tabs.first { $0.id == id }
    }

    // MARK: - Compatibility Shims (delegate to active tab)

    var selectedFileURL: URL? {
        get { activeTab?.fileURL }
        set {
            if newValue == nil {
                activeTabID = nil
            }
        }
    }

    var selectedContent: String {
        get { activeTab?.content ?? "" }
        set { activeTab?.content = newValue }
    }

    var tableOfContents: [TOCItem] {
        get { activeTab?.tableOfContents ?? [] }
        set { activeTab?.tableOfContents = newValue }
    }

    var canGoBack: Bool { activeTab?.canGoBack ?? false }
    var canGoForward: Bool { activeTab?.canGoForward ?? false }

    var scrollToAnchor: String? {
        get { activeTab?.scrollToAnchor }
        set { activeTab?.scrollToAnchor = newValue }
    }

    var webView: WKWebView? {
        get { activeTab?.webView }
        set { activeTab?.webView = newValue }
    }

    func scrollToWebView(anchor: String) {
        activeTab?.scrollToWebView(anchor: anchor)
    }

    /// Kept for callers that reference the default list (e.g. SettingsView's Reset).
    static let defaultExcludedFolders = SettingsStore.defaultExcludedFolders

    var excludedFolders: Set<String> { settings.excludedFolders }

    var sortOrder: SortOrder {
        get { settings.sortOrder }
        set { settings.sortOrder = newValue }
    }

    var hasSidebarContent: Bool {
        !standaloneFiles.isEmpty || !openFolders.isEmpty
    }

    // MARK: - Lifecycle

    private var fsEventStream: FSEventStreamRef?
    private var rescanDebounceTimer: Timer?

    func startWatching() {
        // Fallback: rescan on app focus
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.rescanAllFolders()
        }
    }

    func updateFileWatchers() {
        stopFileWatchers()

        let paths = openFolders.map { $0.url.path }
        guard !paths.isEmpty else { return }

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { (_, info, _, _, _, _) in
                guard let info else { return }
                let appState = Unmanaged<AppState>.fromOpaque(info).takeUnretainedValue()
                DispatchQueue.main.async {
                    appState.rescanDebounceTimer?.invalidate()
                    appState.rescanDebounceTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
                        appState.rescanAllFolders()
                    }
                }
            },
            &context,
            paths as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.3,
            UInt32(kFSEventStreamCreateFlagUseCFTypes)
        ) else { return }

        fsEventStream = stream
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
        FSEventStreamStart(stream)
    }

    func stopFileWatchers() {
        if let stream = fsEventStream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            fsEventStream = nil
        }
    }

    func restoreSession() {
        // No session restore — app starts fresh each time
    }

    func saveSession() {
        // No session persistence
    }

    // MARK: - Tab Operations

    func openInTab(_ url: URL) {
        // If there's already a tab with this URL, select it
        if let existing = tabs.first(where: { $0.fileURL == url }) {
            activeTabID = existing.id
            objectWillChange.send()
            return
        }

        let tab = TabState(fileURL: url, fs: fs)
        tabs.append(tab)
        activeTabID = tab.id
        observeTab(tab)
        saveSession()
    }

    /// Close tab with unsaved changes check
    func closeTabWithCheck(_ tab: TabState) {
        if hasUnsavedChanges && tab.id == activeTabID && viewMode != .preview {
            pendingCloseTab = tab
            showCloseTabAlert = true
        } else {
            closeTab(tab)
        }
    }

    func closeTab(_ tab: TabState) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }

        tabObservers.removeValue(forKey: tab.id)
        tabs.remove(at: index)

        // Remove from standalone files if not in any open folder
        let isInFolder = openFolders.contains { folder in
            folder.files.contains { $0.url == tab.fileURL }
        }
        if !isInFolder {
            standaloneFiles.removeAll { $0.url == tab.fileURL }
        }

        // Select adjacent tab
        if activeTabID == tab.id {
            if tabs.isEmpty {
                activeTabID = nil
            } else if index < tabs.count {
                activeTabID = tabs[index].id
            } else {
                activeTabID = tabs[tabs.count - 1].id
            }
        }
        saveSession()
    }

    func closeOtherTabs(_ tab: TabState) {
        let toRemove = tabs.filter { $0.id != tab.id }
        for t in toRemove {
            tabObservers.removeValue(forKey: t.id)
        }
        tabs = [tab]
        activeTabID = tab.id
        saveSession()
    }

    func closeAllTabs() {
        tabObservers.removeAll()
        tabs.removeAll()
        activeTabID = nil
        saveSession()
    }

    func selectTab(_ tab: TabState) {
        activeTabID = tab.id
        objectWillChange.send()
    }

    func selectNextTab() {
        guard tabs.count > 1, let currentID = activeTabID,
              let index = tabs.firstIndex(where: { $0.id == currentID }) else { return }
        let nextIndex = (index + 1) % tabs.count
        activeTabID = tabs[nextIndex].id
        objectWillChange.send()
    }

    func selectPreviousTab() {
        guard tabs.count > 1, let currentID = activeTabID,
              let index = tabs.firstIndex(where: { $0.id == currentID }) else { return }
        let prevIndex = (index - 1 + tabs.count) % tabs.count
        activeTabID = tabs[prevIndex].id
        objectWillChange.send()
    }

    func closeActiveTab() {
        guard let tab = activeTab else { return }
        closeTabWithCheck(tab)
    }

    private func observeTab(_ tab: TabState) {
        tabObservers[tab.id] = tab.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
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
        updateFileWatchers()

        if let initial = AppState.preferredInitialFile(from: files) {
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
        openInTab(url)
    }

    func goBack() {
        activeTab?.goBack()
        saveSession()
    }

    func goForward() {
        activeTab?.goForward()
        saveSession()
    }

    /// Pick the best file to show when opening a folder:
    /// 1. README file in the root
    /// 2. First file (a-z) in the root
    /// 3. First file overall
    static func preferredInitialFile(from files: [MarkdownFileItem]) -> MarkdownFileItem? {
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
        activeTab?.reload()
    }

    // MARK: - Edit mode helpers

    /// Trigger a re-evaluation of unsaved state (forces SwiftUI to re-check the computed property)
    func checkUnsavedChanges() {
        objectWillChange.send()
    }

    /// Write the current selectedContent back to the selected file URL
    func saveCurrentFile() {
        guard let url = selectedFileURL else { return }
        do {
            try fs.write(selectedContent, to: url)
            activeTab?.contentOnDisk = selectedContent
        } catch {
            dialogs.presentError(title: "Save Failed", message: error.localizedDescription)
        }
    }

    /// Attempt to navigate to a file; if there are unsaved changes, show a confirmation alert.
    func selectFileWithUnsavedCheck(_ url: URL) {
        if hasUnsavedChanges {
            pendingFileURL = url
            showUnsavedAlert = true
        } else {
            selectFile(url)
        }
    }

    func discardAndNavigate() {
        // Reset content to what's on disk
        if let tab = activeTab {
            tab.content = tab.contentOnDisk
        }
        if let url = pendingFileURL {
            pendingFileURL = nil
            selectFile(url)
        }
    }

    func saveAndNavigate() {
        saveCurrentFile()
        if let url = pendingFileURL {
            pendingFileURL = nil
            selectFile(url)
        }
    }

    // MARK: - Local link navigation

    /// Resolve a markdown link target to a concrete file URL. The target may
    /// arrive already absolute (WebKit resolved it against the page's base
    /// file URL) or as a path relative to the current file — including
    /// subdirectories ("docs/setup.md") or parent references ("../foo.md").
    /// Pure: does not check whether the file exists.
    static func resolveLinkedFileURL(target: String, relativeTo currentFile: URL) -> URL {
        if target.hasPrefix("/") {
            return URL(fileURLWithPath: target).standardized
        }
        return currentFile.deletingLastPathComponent()
            .appendingPathComponent(target).standardized
    }

    func navigateToLocalMdFile(relativePath: String) {
        guard let currentFile = selectedFileURL else { return }
        let resolved = AppState.resolveLinkedFileURL(target: relativePath, relativeTo: currentFile)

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
        updateFileWatchers()
        if let selected = selectedFileURL,
           folder.files.contains(where: { $0.url == selected }) {
            activeTabID = nil
        }
    }

    /// Create a new .md file inside a directory, open it in edit mode
    func createFileInFolder(directory: URL) {
        guard var name = dialogs.promptForName(
            title: "New Markdown File",
            message: "Enter a name for the new file:",
            defaultName: "untitled.md"
        ) else { return }

        // Ensure .md extension
        if !name.hasSuffix(".md") && !name.hasSuffix(".markdown") && !name.hasSuffix(".mdown") {
            name += ".md"
        }

        let fileURL = directory.appendingPathComponent(name)

        guard !fs.fileExists(fileURL) else {
            dialogs.presentError(title: "File already exists",
                                 message: "\(name) already exists in this folder.")
            return
        }

        do {
            try fs.write("", to: fileURL)
            rescanAllFolders()
            selectFile(fileURL)
            viewMode = .edit
        } catch {
            dialogs.presentError(title: "Error", message: error.localizedDescription)
        }
    }

    /// Create a new subfolder inside a directory
    func createSubfolder(in directory: URL) {
        guard let name = dialogs.promptForName(
            title: "New Folder",
            message: "Enter a name for the new folder:",
            defaultName: "New Folder"
        ) else { return }

        let folderURL = directory.appendingPathComponent(name)

        do {
            try fs.createDirectory(folderURL)
            rescanAllFolders()
        } catch {
            dialogs.presentError(title: "Error", message: error.localizedDescription)
        }
    }

    func removeStandaloneFile(_ file: MarkdownFileItem) {
        standaloneFiles.removeAll { $0.id == file.id }
        if selectedFileURL == file.url {
            activeTabID = nil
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
        FileScanner.scanFiles(in: folder, excludedFolders: excludedFolders, includeAllFiles: showAllFiles)
    }

    // MARK: - Open panels

    func openFilePanel() {
        for url in dialogs.chooseOpenFiles() {
            openFile(url)
        }
    }

    func openFolderPanel() {
        for url in dialogs.chooseOpenFolders() {
            openFolder(url)
        }
    }

    // MARK: - New File

    func newFile() {
        guard let url = dialogs.chooseSaveURL(title: "New Markdown File",
                                              suggestedName: "Untitled.md") else { return }

        // Create empty file
        do {
            try fs.write("", to: url)
        } catch {
            dialogs.presentError(title: "Could Not Create File", message: error.localizedDescription)
            return
        }

        // Open the new file and switch to edit mode
        openFile(url)
        viewMode = .edit
    }

    // MARK: - Save As

    func saveAsFile() {
        guard let currentURL = selectedFileURL else { return }
        guard let url = dialogs.chooseSaveURL(title: "Save As",
                                              suggestedName: currentURL.lastPathComponent) else { return }

        do {
            try fs.write(selectedContent, to: url)
        } catch {
            dialogs.presentError(title: "Save Failed", message: error.localizedDescription)
            return
        }

        // Open the saved-as file (adds to sidebar and selects it)
        openFile(url)
    }
}
