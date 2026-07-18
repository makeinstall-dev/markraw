// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UniformTypeIdentifiers
import WebKit
import Combine

// Data models (MarkdownFileItem, OpenFolder) and TOCItem live in Models/.

// MARK: - App State

class AppState: ObservableObject {
    /// Injected seams/stores so file IO, dialogs, settings, and the workspace
    /// can be faked in tests.
    private let fs: FileSystemClient
    private let dialogs: DialogService
    private let pdfRenderer: PDFRenderer
    let settings: SettingsStore
    let workspace: WorkspaceStore
    let tabStore: TabStore
    /// Shared across windows so favorites stay in sync; injected by the app.
    let favorites: FavoritesStore
    private var storeObservers = Set<AnyCancellable>()

    init(fileSystem: FileSystemClient = LiveFileSystem(),
         dialogs: DialogService = LiveDialogService(),
         pdfRenderer: PDFRenderer = LiveWebViewPDFRenderer(),
         settings: SettingsStore = SettingsStore(),
         favorites: FavoritesStore = FavoritesStore(),
         workspace: WorkspaceStore? = nil) {
        self.fs = fileSystem
        self.dialogs = dialogs
        self.pdfRenderer = pdfRenderer
        self.settings = settings
        self.favorites = favorites
        self.workspace = workspace ?? WorkspaceStore(settings: settings)
        self.tabStore = TabStore(fs: fileSystem)
        // Re-publish store changes so views observing AppState update.
        for publisher in [self.settings.objectWillChange,
                          self.workspace.objectWillChange,
                          self.tabStore.objectWillChange,
                          self.favorites.objectWillChange] {
            publisher.sink { [weak self] _ in self?.objectWillChange.send() }
                .store(in: &storeObservers)
        }
    }

    // MARK: - Favorites (active file)

    /// Whether the active tab's file is favorited — drives the File-menu toggle.
    var activeFileIsFavorite: Bool {
        guard let url = selectedFileURL else { return false }
        return favorites.isFavorite(url)
    }

    /// Toggle the active file's favorite state.
    func toggleActiveFavorite() {
        guard let url = selectedFileURL else { return }
        favorites.toggle(url)
    }

    /// Workspace data — delegated to `workspace` (views observe AppState, which
    /// re-publishes workspace changes).
    var standaloneFiles: [MarkdownFileItem] { workspace.standaloneFiles }
    var openFolders: [OpenFolder] { workspace.openFolders }

    @Published var focusFileSearch = false      // sidebar filter field (⌘⌥F)
    @Published var focusInFileSearch = false     // toolbar "search in file" field (⌘F)
    @Published var focusGlobalSearch = false     // global search panel field (⌘⇧F)
    @Published var showCommandPalette = false
    @Published var showFolderReorder = false     // "Reorder Folders…" sheet
    @Published var activeSidebarPanel: SidebarPanel = .explorer
    @Published var isSidebarVisible = true
    var showAllFiles: Bool {
        get { settings.showAllFiles }
        set { settings.showAllFiles = newValue }
    }

    /// Set the "show all files" preference and rescan so the sidebar reflects
    /// it immediately. Single entry point shared by the sidebar control and the
    /// View-menu command, so both stay in sync.
    func setShowAllFiles(_ value: Bool) {
        settings.showAllFiles = value
        rescanAllFolders()
    }

    func toggleShowAllFiles() {
        setShowAllFiles(!showAllFiles)
    }

    // MARK: - Font sizes

    // Both surfaces share the same maximum so they can reach the same size.
    static let editorFontRange: ClosedRange<Double> = 9...32
    static let previewFontRange: ClosedRange<Double> = 11...32

    var editorFontSize: Double {
        get { settings.editorFontSize }
        set { settings.editorFontSize = min(max(newValue, Self.editorFontRange.lowerBound), Self.editorFontRange.upperBound) }
    }

    var previewFontSize: Double {
        get { settings.previewFontSize }
        set { settings.previewFontSize = min(max(newValue, Self.previewFontRange.lowerBound), Self.previewFontRange.upperBound) }
    }

    /// Font-size commands act on the surface you're working in: the preview in
    /// preview mode, otherwise the editor (edit and split both edit text).
    private var fontTargetIsEditor: Bool { viewMode != .preview }

    func increaseActiveFontSize() {
        if fontTargetIsEditor { editorFontSize += 1 } else { previewFontSize += 1 }
    }

    func decreaseActiveFontSize() {
        if fontTargetIsEditor { editorFontSize -= 1 } else { previewFontSize -= 1 }
    }

    func resetActiveFontSize() {
        if fontTargetIsEditor {
            editorFontSize = SettingsStore.defaultEditorFontSize
        } else {
            previewFontSize = SettingsStore.defaultPreviewFontSize
        }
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

    // MARK: - Tab Management (delegated to tabStore)

    var tabs: [TabState] { tabStore.tabs }
    var activeTabID: UUID? {
        get { tabStore.activeTabID }
        set { tabStore.activeTabID = newValue }
    }
    var activeTab: TabState? { tabStore.activeTab }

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

    var pendingScrollText: String? {
        get { activeTab?.pendingScrollText }
        set { activeTab?.pendingScrollText = newValue }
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

    // MARK: - Lifecycle

    private let fileWatcher = FileWatcherService()

    func startWatching() {
        fileWatcher.onChange = { [weak self] in self?.handleExternalFileChange() }
        // Fallback: rescan + reconcile open tabs on app focus
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleExternalFileChange()
        }
    }

    /// FSEvents fired (or the app regained focus): refresh the sidebar and
    /// reconcile every open tab against disk — clean tabs reload silently,
    /// tabs with unsaved edits raise a conflict the user resolves.
    func handleExternalFileChange() {
        rescanAllFolders()
        for tab in tabs {
            tab.checkForExternalChanges()
        }
    }

    func updateFileWatchers() {
        // Watch every open folder plus the parent directory of each standalone
        // file, so files opened on their own (not via a folder) are covered.
        let folderPaths = openFolders.map { $0.url.path }
        let standaloneDirs = workspace.standaloneFiles.map { $0.url.deletingLastPathComponent().path }
        fileWatcher.watch(paths: Array(Set(folderPaths + standaloneDirs)))
    }

    func stopFileWatchers() {
        fileWatcher.stop()
    }

    func restoreSession() {
        // No session restore — app starts fresh each time
    }

    func saveSession() {
        // No session persistence
    }

    // MARK: - Tab Operations

    func openInTab(_ url: URL) {
        tabStore.openInTab(url)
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
        // Drop the standalone entry if the file isn't part of an open folder,
        // then let the tab store remove the tab and reselect.
        if !workspace.isInAnyFolder(tab.fileURL) {
            workspace.removeStandaloneFile(matching: tab.fileURL)
        }
        tabStore.closeTab(tab)
    }

    func closeOtherTabs(_ tab: TabState) {
        tabStore.closeOtherTabs(tab)
    }

    func closeAllTabs() {
        tabStore.closeAllTabs()
    }

    func selectTab(_ tab: TabState) {
        tabStore.selectTab(tab)
    }

    func selectNextTab() {
        tabStore.selectNextTab()
    }

    func selectPreviousTab() {
        tabStore.selectPreviousTab()
    }

    func closeActiveTab() {
        guard let tab = activeTab else { return }
        closeTabWithCheck(tab)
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

        if let existing = workspace.folder(for: url) {
            if let first = existing.files.first { selectFile(first.url) }
            return
        }

        let files = workspace.addFolder(url)
        updateFileWatchers()

        if let initial = AppState.preferredInitialFile(from: files, sortOrder: settings.sortOrder) {
            selectFile(initial.url)
        }
    }

    func openFile(_ url: URL) {
        workspace.addStandaloneFile(url)
        updateFileWatchers()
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

    /// Pick the best file to show when opening a folder, honoring the user's
    /// sidebar sort order so the auto-opened file matches the first one
    /// displayed in the sidebar:
    /// 1. README file in the root
    /// 2. First file in the root (per `sortOrder`)
    /// 3. First file overall (per `sortOrder`)
    static func preferredInitialFile(from files: [MarkdownFileItem], sortOrder: SortOrder) -> MarkdownFileItem? {
        let sortedRootFiles = files
            .filter { !$0.relativePath.contains("/") }
            .sorted(by: sortOrder)

        // Prefer README (always wins regardless of sort)
        if let readme = sortedRootFiles.first(where: {
            $0.url.deletingPathExtension().lastPathComponent.lowercased() == "readme"
        }) {
            return readme
        }

        // First root-level file per the user's sort order
        if let first = sortedRootFiles.first {
            return first
        }

        // Fallback to first file overall per the user's sort order
        return files.sorted(by: sortOrder).first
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
            dialogs.presentError(title: String(localized: "Save Failed", comment: "Error alert title when writing a file to disk fails"), message: error.localizedDescription)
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

        guard fs.fileExists(resolved) else { return }

        // Add to standalone if not already tracked (in a folder or standalone).
        if !workspace.isTracked(resolved) {
            workspace.addStandaloneFile(resolved)
            updateFileWatchers()
        }
        selectFile(resolved)
    }

    // MARK: - Folder management

    func removeFolder(_ folder: OpenFolder) {
        workspace.removeFolder(folder)
        updateFileWatchers()
        if let selected = selectedFileURL,
           folder.files.contains(where: { $0.url == selected }) {
            activeTabID = nil
        }
    }

    func moveFolder(fromOffsets source: IndexSet, toOffset destination: Int) {
        workspace.moveFolder(fromOffsets: source, toOffset: destination)
    }

    func moveFolderUp(_ folder: OpenFolder) {
        workspace.moveFolderUp(folder)
    }

    func moveFolderDown(_ folder: OpenFolder) {
        workspace.moveFolderDown(folder)
    }

    /// Position of a root folder in the sidebar, for enabling Move Up/Down.
    func folderIndex(of folder: OpenFolder) -> Int? {
        workspace.openFolders.firstIndex(where: { $0.id == folder.id })
    }

    /// Create a new .md file inside a directory, open it in edit mode
    func createFileInFolder(directory: URL) {
        guard var name = dialogs.promptForName(
            title: String(localized: "New Markdown File", comment: "Title of the prompt for naming a new markdown file"),
            message: String(localized: "Enter a name for the new file:", comment: "Prompt message for naming a new file"),
            defaultName: "untitled.md"
        ) else { return }

        // Ensure .md extension
        if !name.hasSuffix(".md") && !name.hasSuffix(".markdown") && !name.hasSuffix(".mdown") {
            name += ".md"
        }

        let fileURL = directory.appendingPathComponent(name)

        guard !fs.fileExists(fileURL) else {
            dialogs.presentError(title: String(localized: "File already exists", comment: "Error alert title when a file of that name is already present"),
                                 message: String(localized: "\(name) already exists in this folder.", comment: "Error message; %@ is the file name (user data)"))
            return
        }

        do {
            try fs.write("", to: fileURL)
            rescanAllFolders()
            selectFile(fileURL)
            viewMode = .edit
        } catch {
            dialogs.presentError(title: String(localized: "Error", comment: "Generic error alert title"), message: error.localizedDescription)
        }
    }

    /// Create a new subfolder inside a directory
    func createSubfolder(in directory: URL) {
        guard let name = dialogs.promptForName(
            title: String(localized: "New Folder", comment: "Title of the prompt for naming a new folder"),
            message: String(localized: "Enter a name for the new folder:", comment: "Prompt message for naming a new folder"),
            defaultName: String(localized: "New Folder", comment: "Default name suggested for a newly created folder")
        ) else { return }

        let folderURL = directory.appendingPathComponent(name)

        do {
            try fs.createDirectory(folderURL)
            rescanAllFolders()
        } catch {
            dialogs.presentError(title: String(localized: "Error", comment: "Generic error alert title"), message: error.localizedDescription)
        }
    }

    func removeStandaloneFile(_ file: MarkdownFileItem) {
        workspace.removeStandaloneFile(file)
        if selectedFileURL == file.url {
            activeTabID = nil
        }
    }

    // MARK: - File scanning

    func rescanAllFolders() {
        workspace.rescanAll()
    }

    func rescanFolder(_ folder: OpenFolder) {
        workspace.rescanFolder(folder)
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
        guard let url = dialogs.chooseSaveURL(title: String(localized: "New Markdown File", comment: "Save panel title when creating a new file"),
                                              suggestedName: "Untitled.md") else { return }

        // Create empty file
        do {
            try fs.write("", to: url)
        } catch {
            dialogs.presentError(title: String(localized: "Could Not Create File", comment: "Error alert title when a new file can't be created"), message: error.localizedDescription)
            return
        }

        // Open the new file and switch to edit mode
        openFile(url)
        viewMode = .edit
    }

    // MARK: - Save As

    func saveAsFile() {
        guard let currentURL = selectedFileURL else { return }
        guard let url = dialogs.chooseSaveURL(title: String(localized: "Save As", comment: "Save panel title for Save As"),
                                              suggestedName: currentURL.lastPathComponent) else { return }

        do {
            try fs.write(selectedContent, to: url)
        } catch {
            dialogs.presentError(title: String(localized: "Save Failed", comment: "Error alert title when writing a file to disk fails"), message: error.localizedDescription)
            return
        }

        // Open the saved-as file (adds to sidebar and selects it)
        openFile(url)
    }

    // MARK: - PDF Export

    /// Whether the app is currently in dark appearance — drives `.auto` theme
    /// resolution for the PDF export. Uses the effective AppKit appearance when
    /// the app theme follows the system.
    private var appIsDark: Bool {
        switch settings.appTheme {
        case .light: return false
        case .dark: return true
        case .auto:
            let appearance = NSApp?.effectiveAppearance ?? NSAppearance.currentDrawing()
            return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        }
    }

    /// Theme colors used when rendering the PDF. Resolved from the dedicated PDF
    /// export theme setting (independent of the on-screen preview) — either the
    /// currently selected markdown theme or a fixed one.
    func resolvedExportColors() -> ThemeColors {
        settings.exportTheme.resolvedColors(markdownTheme: settings.markdownTheme, appIsDark: appIsDark)
    }

    /// Export the active document to a PDF the user picks. Renders the markdown
    /// off-screen with the resolved export theme, then writes the resulting PDF
    /// bytes to the chosen location.
    func exportToPDF() {
        guard let tab = activeTab else { return }
        let fileURL = tab.fileURL
        let suggestedName = fileURL.deletingPathExtension().lastPathComponent + ".pdf"

        guard let destination = dialogs.choosePDFSaveURL(suggestedName: suggestedName) else { return }

        let colors = resolvedExportColors()
        let width = settings.contentMaxWidth > 0 ? settings.contentMaxWidth : SettingsStore.defaultContentMaxWidth
        let html = HTMLRenderer.page(
            markdown: tab.content,
            themeColors: colors,
            fontSize: settings.previewFontSize,
            contentMaxWidth: settings.contentMaxWidth,
            imageMaxWidth: settings.imageMaxWidth,
            fileDir: fileURL.deletingLastPathComponent().path
        )

        pdfRenderer.renderPDF(html: html,
                              baseDirectory: fileURL.deletingLastPathComponent(),
                              width: width,
                              isDark: colors.isDark) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let data):
                do {
                    try self.fs.writeData(data, to: destination)
                } catch {
                    self.dialogs.presentError(
                        title: String(localized: "Export Failed", comment: "Error alert title when exporting a PDF fails"),
                        message: error.localizedDescription)
                }
            case .failure(let error):
                self.dialogs.presentError(
                    title: String(localized: "Export Failed", comment: "Error alert title when exporting a PDF fails"),
                    message: error.localizedDescription)
            }
        }
    }

    /// Export the active document to a self-contained HTML file the user picks.
    /// Local images are inlined as data URIs so the file is portable, and the
    /// page is rendered in standalone (browser-friendly, theme-locked) mode so
    /// it can be opened anywhere — and printed from the browser, which paginates
    /// far better than we can.
    func exportToHTML() {
        guard let tab = activeTab else { return }
        let fileURL = tab.fileURL
        let suggestedName = fileURL.deletingPathExtension().lastPathComponent + ".html"

        guard let destination = dialogs.chooseHTMLSaveURL(suggestedName: suggestedName) else { return }

        let colors = resolvedExportColors()
        let baseDir = fileURL.deletingLastPathComponent()
        let inlined = ImageInliner.inlineImages(in: tab.content, baseDirectory: baseDir, fileSystem: fs)
        let html = HTMLRenderer.page(
            markdown: inlined,
            themeColors: colors,
            fontSize: settings.previewFontSize,
            contentMaxWidth: settings.contentMaxWidth,
            imageMaxWidth: settings.imageMaxWidth,
            fileDir: baseDir.path,
            standalone: true
        )

        do {
            try fs.write(html, to: destination)
        } catch {
            dialogs.presentError(
                title: String(localized: "Export Failed", comment: "Error alert title when exporting a PDF fails"),
                message: error.localizedDescription)
        }
    }
}
