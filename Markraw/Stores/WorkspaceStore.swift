// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

/// Owns the set of open folders and standalone files, and the folder scanning.
/// Pure data + scanning concern — no tab/selection/watcher logic (that stays in
/// the coordinator). Scanning honors the injected `SettingsStore`.
final class WorkspaceStore: ObservableObject {
    @Published var standaloneFiles: [MarkdownFileItem] = []
    @Published var openFolders: [OpenFolder] = []

    private let settings: SettingsStore

    init(settings: SettingsStore) {
        self.settings = settings
    }

    // MARK: - Scanning

    func scan(_ url: URL) -> [MarkdownFileItem] {
        FileScanner.scanFiles(in: url,
                              excludedFolders: settings.excludedFolders,
                              includeAllFiles: settings.showAllFiles)
    }

    // MARK: - Folders

    func folder(for url: URL) -> OpenFolder? {
        openFolders.first { $0.url == url }
    }

    /// Scan and add a folder. Returns the scanned files (empty if already open).
    @discardableResult
    func addFolder(_ url: URL) -> [MarkdownFileItem] {
        guard folder(for: url) == nil else { return [] }
        let files = scan(url)
        openFolders.append(OpenFolder(id: url, url: url, name: url.lastPathComponent, files: files))
        return files
    }

    func removeFolder(_ folder: OpenFolder) {
        openFolders.removeAll { $0.id == folder.id }
    }

    /// Reorder root folders (display order = array order). Offsets follow the
    /// `ForEach.onMove` convention.
    func moveFolder(fromOffsets source: IndexSet, toOffset destination: Int) {
        openFolders.move(fromOffsets: source, toOffset: destination)
    }

    /// Swap a root folder with its previous neighbor. No-op at the top.
    func moveFolderUp(_ folder: OpenFolder) {
        guard let i = openFolders.firstIndex(where: { $0.id == folder.id }), i > 0 else { return }
        openFolders.swapAt(i, i - 1)
    }

    /// Swap a root folder with its next neighbor. No-op at the bottom.
    func moveFolderDown(_ folder: OpenFolder) {
        guard let i = openFolders.firstIndex(where: { $0.id == folder.id }),
              i < openFolders.count - 1 else { return }
        openFolders.swapAt(i, i + 1)
    }

    func rescanAll() {
        for i in openFolders.indices {
            openFolders[i].files = scan(openFolders[i].url)
        }
    }

    func rescanFolder(_ folder: OpenFolder) {
        guard let i = openFolders.firstIndex(where: { $0.id == folder.id }) else { return }
        openFolders[i].files = scan(openFolders[i].url)
    }

    // MARK: - Standalone files

    func addStandaloneFile(_ url: URL) {
        guard !standaloneFiles.contains(where: { $0.url == url }) else { return }
        standaloneFiles.append(MarkdownFileItem(url: url, relativePath: url.lastPathComponent))
    }

    func removeStandaloneFile(_ file: MarkdownFileItem) {
        standaloneFiles.removeAll { $0.id == file.id }
    }

    func removeStandaloneFile(matching url: URL) {
        standaloneFiles.removeAll { $0.url == url }
    }

    // MARK: - Membership

    func isInAnyFolder(_ url: URL) -> Bool {
        openFolders.contains { $0.files.contains { $0.url == url } }
    }

    func isTracked(_ url: URL) -> Bool {
        standaloneFiles.contains { $0.url == url } || isInAnyFolder(url)
    }
}
