import SwiftUI
import WebKit

struct MarkdownWebView: NSViewRepresentable {
    let markdown: String
    let themeColors: ThemeColors

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView(frame: .zero)
        webView.setValue(false, forKey: "drawsBackground")
        // Let drag events pass through to SwiftUI's onDrop handler
        webView.unregisterDraggedTypes()
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let html = buildHTML()
        webView.loadHTMLString(html, baseURL: Bundle.main.resourceURL)
    }

    private func buildHTML() -> String {
        let escaped = markdown
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "</script>", with: "<\\/script>")

        let c = themeColors

        return """
        <!DOCTYPE html>
        <html data-color-mode="\(c.colorMode)" data-\(c.colorMode)-theme="\(c.colorMode)">
        <head>
            <meta charset="utf-8">
            <link rel="stylesheet" href="github-markdown.css">
            <link rel="stylesheet" href="\(c.highlightCSS).css">
            <script src="highlight.min.js"></script>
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
                    max-width: 980px;
                    margin: 0 auto;
                    padding: 32px;
                    background-color: \(c.background);
                    color: \(c.foreground);
                    color-scheme: \(c.colorMode);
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
                }
                /* Override github-markdown.css link/heading colors for non-GitHub themes */
                \(c.colorMode == "dark" ? """
                .markdown-body a { color: #58a6ff; }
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
            <script src="marked.min.js"></script>
        </head>
        <body>
            <article class="markdown-body" id="content"></article>
            <script>
                marked.setOptions({ gfm: true, breaks: false });
                const md = `\(escaped)`;
                document.getElementById('content').innerHTML = marked.parse(md);
                hljs.highlightAll();
            </script>
        </body>
        </html>
        """
    }
}
