// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import WebKit

// The HTML page template and the bundled CSS/JS resources it embeds now live in
// `Helpers/HTMLRenderer.swift`, shared with the off-screen PDF export renderer.

// MARK: - MarkdownWebView

struct MarkdownWebView: NSViewRepresentable {
    let markdown: String
    let themeColors: ThemeColors
    let searchQuery: String
    var searchNavigation: SearchNavigation = .idle
    let currentFileURL: URL?
    var contentMaxWidth: Double = 980
    var imageMaxWidth: Double = 100
    var fontSize: Double = 16
    /// A line of text to scroll to (and flash) once the page renders — set when
    /// a global-search result is clicked. Applied on load, then cleared via
    /// `onScrollConsumed` so a later reload (theme change etc.) won't re-scroll.
    var scrollToText: String?
    var onLocalMdLink: ((String) -> Void)?
    var onWebViewReady: ((WKWebView) -> Void)?
    var onScrollConsumed: (() -> Void)?
    var onMatchUpdate: ((Int, Int) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "linkClick")

        let webView = WKWebView(frame: .zero, configuration: config)
        // The HTML paints its own html/body background; this only covers the
        // pre-render frame and overscroll, replacing the old private
        // "drawsBackground" KVC with supported API.
        webView.underPageBackgroundColor = themeColors.nsBackground
        webView.unregisterDraggedTypes()
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView
        onWebViewReady?(webView)
        return webView
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        // Balance the add(_:name:) in makeNSView so the controller stops
        // strongly retaining the coordinator when the view goes away.
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
        // Covers the "window closed before the load finished" case, where
        // didFinish/didFail never get to delete the temp page.
        coordinator.cleanupTempFile()
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let coordinator = context.coordinator
        let themeKey = themeColors.colorMode + themeColors.background + "\(contentMaxWidth)-\(imageMaxWidth)"
        let fileDirPath = currentFileURL?.deletingLastPathComponent().path ?? ""
        let filePath = currentFileURL?.path ?? ""
        coordinator.parent = self

        // Keep the webView reference up to date (important when switching tabs)
        onWebViewReady?(webView)

        let themeChanged = themeKey != coordinator.currentTheme
        let dirChanged = fileDirPath != coordinator.currentFileDir
        // Switching to a different file (e.g. another tab) must do a full reload,
        // not the JS fast path — the fast path is only for live edits to the same
        // file. Re-rendering a different file in place leaves images broken because
        // the page's file read-access context isn't re-established. (dir can match
        // when two files share a folder, so track the file path too.)
        let fileChanged = filePath != coordinator.currentFilePath
        let contentChanged = markdown != coordinator.currentMarkdown

        if themeChanged || dirChanged || fileChanged || !coordinator.templateLoaded {
            // Full reload needed: theme changed, or a different file/dir was opened
            coordinator.currentMarkdown = markdown
            coordinator.currentTheme = themeKey
            coordinator.currentFileDir = fileDirPath
            coordinator.currentFilePath = filePath
            coordinator.templateLoaded = true
            // Re-pin before the reload so the brief unpainted frame between
            // navigation and first render already shows the new theme.
            webView.underPageBackgroundColor = themeColors.nsBackground
            let html = buildHTML()

            let fileDir = currentFileURL?.deletingLastPathComponent()
                ?? FileManager.default.temporaryDirectory
            let tempFile = fileDir.appendingPathComponent(coordinator.tempFileName)
            try? html.write(to: tempFile, atomically: true, encoding: .utf8)
            webView.loadFileURL(tempFile, allowingReadAccessTo: fileDir)
            coordinator.tempFileToClean = tempFile
            coordinator.currentFontSize = fontSize
            coordinator.pendingSearch = searchQuery
            coordinator.pendingScroll = scrollToText ?? ""
        } else if contentChanged {
            // Fast path: just update the markdown content via JavaScript
            coordinator.currentMarkdown = markdown
            let escaped = JSEscape.templateLiteral(markdown)
            let escapedDir = JSEscape.templateLiteral(fileDirPath)
            webView.evaluateJavaScript("renderMarkdown(`\(escaped)`, `\(escapedDir)`)") { _, _ in }
            coordinator.pendingSearch = searchQuery
        } else if fontSize != coordinator.currentFontSize {
            // Live-update the base font size without reloading (preserves scroll).
            coordinator.currentFontSize = fontSize
            webView.evaluateJavaScript("setBaseFontSize(\(Int(fontSize)))") { _, _ in }
        } else if searchQuery != coordinator.currentSearch {
            coordinator.runSearch(searchQuery, in: webView)
        } else if let text = scrollToText, !text.isEmpty {
            // File already loaded (e.g. clicking a result in the active tab):
            // scroll now instead of waiting for a page load that won't happen.
            coordinator.runScroll(text, in: webView)
        }

        // Navigation requests are independent of the branches above — the user
        // can press next/prev while the query is unchanged.
        if searchNavigation.token != coordinator.currentSearchNavToken
            && searchNavigation.token > 0
            && coordinator.templateLoaded
            && !coordinator.currentSearch.isEmpty {
            coordinator.currentSearchNavToken = searchNavigation.token
            coordinator.runSearchNavigation(searchNavigation.direction, in: webView)
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        static let mdExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

        var parent: MarkdownWebView
        weak var webView: WKWebView?
        var currentMarkdown = ""
        var currentTheme = ""
        var currentFileDir = ""
        var currentFilePath = ""
        var currentSearch = ""
        var pendingSearch = ""
        var pendingScroll = ""
        var currentSearchNavToken = 0
        var currentFontSize: Double = 16
        var templateLoaded = false
        var tempFileToClean: URL?
        /// Unique per webview so two windows previewing the same folder never
        /// overwrite each other's page; stable per coordinator so successive
        /// reloads reuse one file instead of littering. The `.markraw-` prefix
        /// is what `FileScanner` filters out of sidebar listings.
        let tempFileName = ".markraw-preview-\(UUID().uuidString).html"

        init(parent: MarkdownWebView) {
            self.parent = parent
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "linkClick",
                  let body = message.body as? [String: Any],
                  let resolved = body["resolved"] as? String,
                  let url = URL(string: resolved) else { return }
            routeLinkClick(url)
        }

        /// Handle a clicked link. Local `.md` files open in the app; other local
        /// files (images, PDFs, HTML…) and web/mail/tel links open in the user's
        /// default app. Anchor scrolling is handled in JavaScript before the
        /// message is ever posted. Returns `true` if the link was handled, so a
        /// navigation-delegate caller knows to cancel the pending navigation.
        @discardableResult
        func routeLinkClick(_ url: URL) -> Bool {
            if url.isFileURL {
                if Coordinator.mdExtensions.contains(url.pathExtension.lowercased()) {
                    let target = url.path
                    DispatchQueue.main.async {
                        self.parent.onLocalMdLink?(target)
                    }
                } else {
                    // Non-markdown local files open in their default app.
                    NSWorkspace.shared.open(url)
                }
                return true
            }

            if let scheme = url.scheme?.lowercased(),
               ["http", "https", "mailto", "tel"].contains(scheme) {
                NSWorkspace.shared.open(url)
                return true
            }

            // Unknown schemes (javascript:, data:, …) are intentionally ignored.
            return false
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            // Allow initial page load and in-page navigation
            if navigationAction.navigationType == .other {
                decisionHandler(.allow)
                return
            }

            // Handle anchor links (scroll within page)
            // Check fragment first, regardless of path — anchor links from temp files
            // have a path but should still scroll. URL.fragment is percent-encoded
            // (e.g. "caf%C3%A9"), so decode it to match the heading id.
            if let rawFragment = url.fragment, !rawFragment.isEmpty {
                decisionHandler(.cancel)
                let fragment = rawFragment.removingPercentEncoding ?? rawFragment
                let escaped = JSEscape.singleQuoted(fragment)
                webView.evaluateJavaScript("""
                    (function() {
                        var el = document.getElementById('\(escaped)');
                        if (el) { el.scrollIntoView({ behavior: 'smooth', block: 'start' }); }
                    })();
                """) { _, _ in }
                return
            }

            // Fallback for any link navigation not caught by the JS interceptor
            // (which posts to the linkClick message handler). If routeLinkClick
            // handles it, cancel the navigation; otherwise allow it through.
            if routeLinkClick(url) {
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if !pendingSearch.isEmpty {
                runSearch(pendingSearch, in: webView)
            }
            if !pendingScroll.isEmpty {
                runScroll(pendingScroll, in: webView)
                pendingScroll = ""
            }
            cleanupTempFile()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            cleanupTempFile()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            cleanupTempFile()
        }

        func cleanupTempFile() {
            if let tempFile = tempFileToClean {
                try? FileManager.default.removeItem(at: tempFile)
                tempFileToClean = nil
            }
        }

        func runSearch(_ query: String, in webView: WKWebView) {
            currentSearch = query
            if query.isEmpty {
                webView.evaluateJavaScript("clearSearch()") { _, _ in }
                DispatchQueue.main.async { [weak self] in
                    self?.parent.onMatchUpdate?(0, -1)
                }
            } else {
                let escaped = JSEscape.singleQuoted(query)
                webView.evaluateJavaScript("searchInPage('\(escaped)')") { [weak self] result, _ in
                    guard let self,
                          let dict = result as? [String: Any],
                          let count = dict["count"] as? Int,
                          let active = dict["active"] as? Int else { return }
                    DispatchQueue.main.async {
                        self.parent.onMatchUpdate?(count, active)
                    }
                }
            }
        }

        func runSearchNavigation(_ direction: SearchNavigation.Direction, in webView: WKWebView) {
            let js = direction == .next ? "nextMatch()" : "prevMatch()"
            webView.evaluateJavaScript(js) { [weak self] result, _ in
                guard let self,
                      let dict = result as? [String: Any],
                      let count = dict["count"] as? Int,
                      let active = dict["active"] as? Int else { return }
                DispatchQueue.main.async {
                    self.parent.onMatchUpdate?(count, active)
                }
            }
        }

        /// Scroll the rendered preview to the line of text from a clicked
        /// global-search result, then tell the owner it's been applied so the
        /// pending target is cleared (a later reload must not re-scroll).
        func runScroll(_ text: String, in webView: WKWebView) {
            guard !text.isEmpty else { return }
            let escaped = JSEscape.singleQuoted(text)
            webView.evaluateJavaScript("scrollToText('\(escaped)')") { _, _ in }
            DispatchQueue.main.async { [weak self] in
                self?.parent.onScrollConsumed?()
            }
        }
    }

    // MARK: - HTML Builder

    private func buildHTML() -> String {
        HTMLRenderer.page(
            markdown: markdown,
            themeColors: themeColors,
            fontSize: fontSize,
            contentMaxWidth: contentMaxWidth,
            imageMaxWidth: imageMaxWidth,
            fileDir: currentFileURL?.deletingLastPathComponent().path ?? ""
        )
    }
}
