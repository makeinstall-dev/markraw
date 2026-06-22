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
    @Published var tableOfContents: [TOCItem] = []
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
