// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import WebKit

// MARK: - Tab State

class TabState: ObservableObject, Identifiable, Hashable {
    let id: UUID
    @Published var fileURL: URL
    @Published var content: String = ""
    /// Content as it was last read from (or saved to) disk
    @Published var contentOnDisk: String = ""
    @Published var backStack: [URL] = []
    @Published var forwardStack: [URL] = []
    @Published var scrollToAnchor: String?
    /// A line of text to scroll to (and briefly flash) in the rendered preview
    /// once it finishes loading — set when a global-search result is clicked.
    /// Cleared by the preview after it has been applied.
    @Published var pendingScrollText: String?
    @Published var tableOfContents: [TOCItem] = []
    /// True when the file changed on disk while this tab has unsaved edits, so
    /// the two versions have diverged and the user must resolve the conflict.
    @Published var hasExternalChange = false
    /// The disk content captured when an external change collided with local
    /// edits. Held so "Reload" can apply it without re-reading the file.
    private(set) var externalDiskContent: String?
    weak var webView: WKWebView?

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    private var isNavigatingHistory = false
    private let fs: FileSystemClient

    init(id: UUID = UUID(), fileURL: URL, fs: FileSystemClient = LiveFileSystem()) {
        self.id = id
        self.fileURL = fileURL
        self.fs = fs
        loadFileContent(fileURL)
    }

    // MARK: - Hashable / Equatable

    static func == (lhs: TabState, rhs: TabState) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    // MARK: - Navigation

    func navigate(to url: URL) {
        if !isNavigatingHistory {
            backStack.append(fileURL)
            forwardStack.removeAll()
        }
        fileURL = url
        loadFileContent(url)
        isNavigatingHistory = false
    }

    func goBack() {
        guard let prev = backStack.popLast() else { return }
        forwardStack.append(fileURL)
        isNavigatingHistory = true
        fileURL = prev
        loadFileContent(prev)
        isNavigatingHistory = false
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(fileURL)
        isNavigatingHistory = true
        fileURL = next
        loadFileContent(next)
        isNavigatingHistory = false
    }

    func reload() {
        loadFileContent(fileURL)
    }

    /// Repoint this tab to a new file URL (the underlying file was renamed
    /// underneath us). Updates `fileURL` and patches back/forward history so
    /// they don't try to reload the old (now-missing) path. Does NOT reload
    /// content — callers decide whether to discard current edits (use
    /// `reload()`), adopt the disk version at the new path, or write the
    /// current edits to the new path via `saveCurrentFile`.
    func repoint(to newURL: URL, from oldURL: URL) {
        fileURL = newURL
        backStack = backStack.map { $0 == oldURL ? newURL : $0 }
        forwardStack = forwardStack.map { $0 == oldURL ? newURL : $0 }
    }

    /// Drop any history entries that point at `oldURL` (without adopting the
    /// rename) so back / forward navigation can't land on a path that no
    /// longer exists. Use when the file was deleted or moved out from under us.
    func forgetHistory(of oldURL: URL) {
        backStack.removeAll { $0 == oldURL }
        forwardStack.removeAll { $0 == oldURL }
    }

    // MARK: - External change detection

    /// Reconcile this tab against the file on disk after an external write.
    /// - No on-disk change vs. our baseline → nothing to do (also clears a
    ///   stale conflict if the external content was reverted).
    /// - On-disk change and no local edits → reload silently so the preview
    ///   tracks the file live.
    /// - On-disk change while we have unsaved edits → flag a conflict and hold
    ///   the disk content for the user to reload or discard.
    func checkForExternalChanges() {
        // File missing (deleted/renamed/mid-write swap) — leave the tab as-is.
        guard fs.fileExists(fileURL), let diskContent = try? fs.read(fileURL) else { return }

        guard diskContent != contentOnDisk else {
            // Disk matches our baseline; drop any conflict that was resolved
            // externally (e.g. the other editor reverted its change).
            if hasExternalChange {
                hasExternalChange = false
                externalDiskContent = nil
            }
            return
        }

        if content == contentOnDisk {
            // No local edits — safe to adopt the new disk content.
            content = diskContent
            contentOnDisk = diskContent
            tableOfContents = TOCItem.extract(from: diskContent)
            hasExternalChange = false
            externalDiskContent = nil
        } else {
            // Local edits collide with the external change — ask the user.
            externalDiskContent = diskContent
            hasExternalChange = true
        }
    }

    /// Resolve a conflict by discarding local edits and taking the disk version.
    func reloadFromDisk() {
        guard let disk = externalDiskContent ?? (try? fs.read(fileURL)) else { return }
        content = disk
        contentOnDisk = disk
        tableOfContents = TOCItem.extract(from: disk)
        hasExternalChange = false
        externalDiskContent = nil
    }

    /// Resolve a conflict by keeping the in-app edits. Adopts the disk content
    /// as the new save baseline, so the edits now diff against what's actually
    /// on disk and the next save overwrites it.
    func keepLocalVersion() {
        if let disk = externalDiskContent {
            contentOnDisk = disk
        }
        hasExternalChange = false
        externalDiskContent = nil
    }

    // MARK: - Scrolling

    func scrollToWebView(anchor: String) {
        let escaped = anchor.replacingOccurrences(of: "'", with: "\\'")
        webView?.evaluateJavaScript(
            "document.getElementById('\(escaped)')?.scrollIntoView({ behavior: 'smooth', block: 'start' })"
        ) { _, _ in }
    }

    // MARK: - Private

    private func loadFileContent(_ url: URL) {
        do {
            content = try fs.read(url)
        } catch {
            content = "> **Error:** Could not read file.\n>\n> `\(error.localizedDescription)`"
        }
        contentOnDisk = content
        tableOfContents = TOCItem.extract(from: content)
    }
}
