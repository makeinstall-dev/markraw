// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import WebKit

// MARK: - Bundled resources (read once at launch)

private let bundledCSS: String = {
    let names = ["github-markdown", "github-highlight", "github-highlight-dark"]
    return names.compactMap { name in
        guard let url = Bundle.main.url(forResource: name, withExtension: "css"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return "/* \(name).css */\n\(content)"
    }.joined(separator: "\n")
}()

private let bundledMarked: String = {
    guard let url = Bundle.main.url(forResource: "marked.min", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

private let bundledHighlight: String = {
    guard let url = Bundle.main.url(forResource: "highlight.min", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

// MARK: - MarkdownWebView

struct MarkdownWebView: NSViewRepresentable {
    let markdown: String
    let themeColors: ThemeColors
    let searchQuery: String
    let currentFileURL: URL?
    var contentMaxWidth: Double = 980
    var imageMaxWidth: Double = 100
    var fontSize: Double = 16
    var onLocalMdLink: ((String) -> Void)?
    var onWebViewReady: ((WKWebView) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "linkClick")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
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
            let html = buildHTML()

            let fileDir = currentFileURL?.deletingLastPathComponent()
                ?? FileManager.default.temporaryDirectory
            let tempFile = fileDir.appendingPathComponent(".mdviewer-preview.html")
            try? html.write(to: tempFile, atomically: true, encoding: .utf8)
            webView.loadFileURL(tempFile, allowingReadAccessTo: fileDir)
            coordinator.tempFileToClean = tempFile
            coordinator.currentFontSize = fontSize
            coordinator.pendingSearch = searchQuery
        } else if contentChanged {
            // Fast path: just update the markdown content via JavaScript
            coordinator.currentMarkdown = markdown
            let escaped = markdown
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "`", with: "\\`")
                .replacingOccurrences(of: "$", with: "\\$")
                .replacingOccurrences(of: "</script>", with: "<\\/script>")
            webView.evaluateJavaScript("renderMarkdown(`\(escaped)`, `\(fileDirPath)`)") { _, _ in }
            coordinator.pendingSearch = searchQuery
        } else if fontSize != coordinator.currentFontSize {
            // Live-update the base font size without reloading (preserves scroll).
            coordinator.currentFontSize = fontSize
            webView.evaluateJavaScript("setBaseFontSize(\(Int(fontSize)))") { _, _ in }
        } else if searchQuery != coordinator.currentSearch {
            coordinator.runSearch(searchQuery, in: webView)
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
        var currentFontSize: Double = 16
        var templateLoaded = false
        var tempFileToClean: URL?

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
            // have a path but should still scroll
            if let fragment = url.fragment, !fragment.isEmpty {
                decisionHandler(.cancel)
                let escaped = fragment.replacingOccurrences(of: "'", with: "\\'")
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
            if let tempFile = tempFileToClean {
                try? FileManager.default.removeItem(at: tempFile)
                tempFileToClean = nil
            }
        }

        func runSearch(_ query: String, in webView: WKWebView) {
            currentSearch = query
            if query.isEmpty {
                webView.evaluateJavaScript("clearSearch()") { _, _ in }
            } else {
                let escaped = query
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "'", with: "\\'")
                webView.evaluateJavaScript("searchInPage('\(escaped)')") { _, _ in }
            }
        }
    }

    // MARK: - HTML Builder

    private func buildHTML() -> String {
        let escaped = markdown
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "</script>", with: "<\\/script>")

        let c = themeColors
        let fileDir = currentFileURL?.deletingLastPathComponent().path ?? ""
        let highlightColor = c.isDark ? "rgba(255, 235, 59, 0.3)" : "rgba(255, 235, 59, 0.6)"
        let activeHighlight = c.isDark ? "rgba(255, 152, 0, 0.5)" : "rgba(255, 152, 0, 0.7)"

        return """
        <!DOCTYPE html>
        <html data-color-mode="\(c.colorMode)" data-\(c.colorMode)-theme="\(c.colorMode)">
        <head>
            <meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src file: data: https: http:; font-src file: data: https:; connect-src 'none'; base-uri 'none'">
            <style>\(bundledCSS)</style>
            <style>
                html, body {
                    margin: 0;
                    padding: 0;
                    background-color: \(c.background);
                    color: \(c.foreground);
                }
                .markdown-body {
                    box-sizing: border-box;
                    min-width: 200px;
                    \(contentMaxWidth > 0 ? "max-width: \(Int(contentMaxWidth))px;" : "")
                    margin: 0 auto;
                    padding: 32px;
                    font-size: \(Int(fontSize))px;
                    background-color: \(c.background);
                    color: \(c.foreground);
                    color-scheme: \(c.colorMode);
                }
                .markdown-body img {
                    max-width: \(Int(imageMaxWidth))%;
                }
                .markdown-body pre {
                    background-color: \(c.codeBg);
                }
                .markdown-body pre code {
                    background-color: transparent;
                }
                .markdown-body code {
                    background-color: \(c.inlineCodeBg);
                }
                .hljs {
                    background: \(c.hljsBg) !important;
                    color: \(c.syntax.base) !important;
                }
                .hljs-comment, .hljs-quote { color: \(c.syntax.comment); }
                .hljs-keyword, .hljs-selector-tag, .hljs-type { color: \(c.syntax.keyword); }
                .hljs-string, .hljs-attr, .hljs-addition { color: \(c.syntax.string); }
                .hljs-number, .hljs-literal, .hljs-variable { color: \(c.syntax.number); }
                .hljs-title, .hljs-section, .hljs-built_in { color: \(c.syntax.function); }
                .hljs-name, .hljs-tag { color: \(c.syntax.tag); }
                mark.search-hl {
                    background-color: \(highlightColor);
                    color: inherit;
                    border-radius: 2px;
                    padding: 0 1px;
                }
                mark.search-hl.active {
                    background-color: \(activeHighlight);
                }
                \(c.colorMode == "dark" ? """
                .markdown-body a { color: \(c.syntax.link); }
                .markdown-body h1, .markdown-body h2 {
                    border-bottom-color: \(c.codeBg);
                }
                .markdown-body hr {
                    background-color: \(c.codeBg);
                }
                .markdown-body blockquote {
                    border-left-color: \(c.codeBg);
                    color: \(c.foreground);
                }
                .markdown-body table tr {
                    background-color: \(c.background);
                    border-top-color: \(c.codeBg);
                }
                .markdown-body table td, .markdown-body table th {
                    border-color: \(c.codeBg);
                }
                .markdown-body table tr:nth-child(2n) {
                    background-color: \(c.codeBg);
                }
                """ : "")
            </style>
            <script>\(bundledHighlight)</script>
            <script>\(bundledMarked)</script>
        </head>
        <body>
            <article class="markdown-body" id="content"></article>
            <script>
                // Custom renderer to add GitHub-style id slugs to headings
                const renderer = new marked.Renderer();
                renderer.heading = function({ tokens, depth }) {
                    const text = this.parser.parseInline(tokens);
                    const raw = tokens.map(t => t.raw || t.text || '').join('');
                    const slug = raw.toLowerCase()
                        .replace(/<[^>]*>/g, '')
                        .replace(/[^\\w\\s-]/g, '')
                        .replace(/\\s+/g, '-')
                        .replace(/-+/g, '-')
                        .trim();
                    return '<h' + depth + ' id="' + slug + '">' + text + '</h' + depth + '>';
                };
                marked.setOptions({ gfm: true, breaks: false, renderer: renderer });

                // Intercept all link clicks. In-page anchors scroll here; every
                // other link is handed to Swift via the linkClick message
                // handler. We do this instead of relying on the navigation
                // delegate because programmatic/file-URL clicks don't always
                // reach decidePolicyFor, which left local .md links dead.
                document.addEventListener('click', function(e) {
                    var target = e.target.closest('a');
                    if (!target) return;
                    var href = target.getAttribute('href');
                    if (!href) return;
                    if (href.startsWith('#')) {
                        e.preventDefault();
                        var el = document.getElementById(href.substring(1));
                        if (el) el.scrollIntoView({ behavior: 'smooth', block: 'start' });
                        return;
                    }
                    e.preventDefault();
                    try {
                        window.webkit.messageHandlers.linkClick.postMessage({
                            href: href,
                            resolved: target.href
                        });
                    } catch (err) {}
                });

                function setBaseFontSize(px) {
                    document.getElementById('content').style.fontSize = px + 'px';
                }

                function renderMarkdown(md, fileDir) {
                    document.getElementById('content').innerHTML = marked.parse(md);
                    if (fileDir) {
                        document.querySelectorAll('img').forEach(img => {
                            const src = img.getAttribute('src');
                            if (src && !src.startsWith('http') && !src.startsWith('file:') && !src.startsWith('data:')) {
                                img.src = fileDir + '/' + src;
                            }
                        });
                    }
                    hljs.highlightAll();
                    window.scrollTo(0, 0);
                }

                // Initial render
                renderMarkdown(`\(escaped)`, `\(fileDir)`);

                // --- In-file search ---
                let searchMatches = [];
                let activeMatchIndex = -1;

                function clearSearch() {
                    document.querySelectorAll('mark.search-hl').forEach(m => {
                        const parent = m.parentNode;
                        parent.replaceChild(document.createTextNode(m.textContent), m);
                        parent.normalize();
                    });
                    searchMatches = [];
                    activeMatchIndex = -1;
                }

                function searchInPage(query) {
                    clearSearch();
                    if (!query) return;

                    const content = document.getElementById('content');
                    const walker = document.createTreeWalker(content, NodeFilter.SHOW_TEXT, null, false);
                    const textNodes = [];
                    while (walker.nextNode()) textNodes.push(walker.currentNode);

                    const lowerQuery = query.toLowerCase();

                    textNodes.reverse().forEach(node => {
                        const text = node.textContent;
                        const lowerText = text.toLowerCase();
                        let idx = lowerText.lastIndexOf(lowerQuery);
                        while (idx >= 0) {
                            const range = document.createRange();
                            range.setStart(node, idx);
                            range.setEnd(node, idx + query.length);
                            const mark = document.createElement('mark');
                            mark.className = 'search-hl';
                            range.surroundContents(mark);
                            idx = lowerText.lastIndexOf(lowerQuery, idx - 1);
                        }
                    });

                    searchMatches = Array.from(document.querySelectorAll('mark.search-hl'));
                    if (searchMatches.length > 0) {
                        activeMatchIndex = 0;
                        searchMatches[0].classList.add('active');
                        searchMatches[0].scrollIntoView({ behavior: 'smooth', block: 'center' });
                    }
                }

                function nextMatch() {
                    if (searchMatches.length === 0) return;
                    searchMatches[activeMatchIndex]?.classList.remove('active');
                    activeMatchIndex = (activeMatchIndex + 1) % searchMatches.length;
                    searchMatches[activeMatchIndex].classList.add('active');
                    searchMatches[activeMatchIndex].scrollIntoView({ behavior: 'smooth', block: 'center' });
                }

                function prevMatch() {
                    if (searchMatches.length === 0) return;
                    searchMatches[activeMatchIndex]?.classList.remove('active');
                    activeMatchIndex = (activeMatchIndex - 1 + searchMatches.length) % searchMatches.length;
                    searchMatches[activeMatchIndex].classList.add('active');
                    searchMatches[activeMatchIndex].scrollIntoView({ behavior: 'smooth', block: 'center' });
                }
            </script>
        </body>
        </html>
        """
    }
}
