// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

/// Owns the set of open folders and standalone files, and the folder scanning.
/// Pure data + scanning concern — no tab/selection/watcher logic (that stays in
/// the coordinator). Scanning honors the injected `SettingsStore`.
@MainActor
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

    /// Monotonic ticket for rescans: only the newest rescan's results are
    /// applied, so a burst of FSEvents can't land stale snapshots out of order.
    private var rescanGeneration = 0

    /// Re-walk every open folder **off the main thread** and publish the
    /// results in a single `openFolders` assignment (one `objectWillChange`
    /// instead of one per folder). Returns the task so callers — tests, mainly
    /// — can await completion; production call sites fire-and-forget.
    @discardableResult
    func rescanAll() -> Task<Void, Never> {
        rescanGeneration += 1
        let generation = rescanGeneration
        // Snapshot inputs on the caller's (main) thread; the walk itself only
        // touches these values and the filesystem.
        let targets = openFolders.map { ($0.id, $0.url) }
        let excluded = settings.excludedFolders
        let includeAll = settings.showAllFiles
        return Task { [weak self] in
            let scanned: [(URL, [MarkdownFileItem])] = await Task.detached(priority: .utility) {
                targets.map { id, url in
                    (id, FileScanner.scanFiles(in: url, excludedFolders: excluded, includeAllFiles: includeAll))
                }
            }.value
            // @Published state must only change on the main thread.
            await MainActor.run { [weak self] in
                guard let self, self.rescanGeneration == generation else { return }
                self.applyScanResults(scanned)
            }
        }
    }

    /// Same shape as `rescanAll` for a single folder. Doesn't take a
    /// generation ticket — a per-folder result is applied by folder id, and
    /// the last writer for a folder always carries the newest disk walk.
    @discardableResult
    func rescanFolder(_ folder: OpenFolder) -> Task<Void, Never> {
        let target = (folder.id, folder.url)
        let excluded = settings.excludedFolders
        let includeAll = settings.showAllFiles
        return Task { [weak self] in
            let files = await Task.detached(priority: .utility) {
                FileScanner.scanFiles(in: target.1, excludedFolders: excluded, includeAllFiles: includeAll)
            }.value
            await MainActor.run { [weak self] in
                self?.applyScanResults([(target.0, files)])
            }
        }
    }

    /// Merge scan results back by folder id (a folder removed or reordered
    /// mid-scan is handled naturally) and publish once.
    private func applyScanResults(_ scanned: [(URL, [MarkdownFileItem])]) {
        var folders = openFolders
        for (id, files) in scanned {
            if let i = folders.firstIndex(where: { $0.id == id }) {
                folders[i].files = files
            }
        }
        openFolders = folders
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
