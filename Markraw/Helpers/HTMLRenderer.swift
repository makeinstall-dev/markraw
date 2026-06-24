// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - Bundled resources (read once at launch)
//
// Shared by the live preview (`MarkdownWebView`) and the off-screen PDF export
// renderer (`LiveWebViewPDFRenderer`), so both produce byte-identical HTML.

let bundledCSS: String = {
    let names = ["github-markdown", "github-highlight", "github-highlight-dark"]
    return names.compactMap { name in
        guard let url = Bundle.main.url(forResource: name, withExtension: "css"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return "/* \(name).css */\n\(content)"
    }.joined(separator: "\n")
}()

let bundledMarked: String = {
    guard let url = Bundle.main.url(forResource: "marked.min", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

let bundledHighlight: String = {
    guard let url = Bundle.main.url(forResource: "highlight.min", withExtension: "js"),
          let content = try? String(contentsOf: url, encoding: .utf8) else { return "" }
    return content
}()

// MARK: - HTML Renderer

/// Builds the full HTML page that renders a markdown document with marked.js +
/// highlight.js + GitHub CSS. Pure (no UIKit/WebKit) so it can be reused by the
/// live `WKWebView` preview and the off-screen PDF export path alike.
enum HTMLRenderer {
    static func page(
        markdown: String,
        themeColors: ThemeColors,
        fontSize: Double,
        contentMaxWidth: Double,
        imageMaxWidth: Double,
        fileDir: String
    ) -> String {
        let escaped = markdown
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "</script>", with: "<\\/script>")

        let c = themeColors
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
