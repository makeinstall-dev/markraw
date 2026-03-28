import SwiftUI
import WebKit

struct MarkdownWebView: NSViewRepresentable {
    let markdown: String
    let darkMode: Bool

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView(frame: .zero)
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let html = buildHTML()
        webView.loadHTMLString(html, baseURL: Bundle.main.resourceURL)
    }

    private func buildHTML() -> String {
        // Escape the markdown so it's safe inside a JS template literal
        let escaped = markdown
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "</script>", with: "<\\/script>")

        let bg = darkMode ? "#0d1117" : "#ffffff"
        let fg = darkMode ? "#e6edf3" : "#1f2328"
        let colorMode = darkMode ? "dark" : "light"

        return """
        <!DOCTYPE html>
        <html data-color-mode="\(colorMode)" data-\(colorMode)-theme="\(colorMode)">
        <head>
            <meta charset="utf-8">
            <link rel="stylesheet" href="github-markdown.css">
            <link rel="stylesheet" href="\(darkMode ? "github-highlight-dark" : "github-highlight").css">
            <script src="highlight.min.js"></script>
            <style>
                html, body {
                    margin: 0;
                    padding: 0;
                    background-color: \(bg);
                    color: \(fg);
                }
                .markdown-body {
                    box-sizing: border-box;
                    min-width: 200px;
                    max-width: 980px;
                    margin: 0 auto;
                    padding: 32px;
                    background-color: \(bg);
                    color-scheme: \(colorMode);
                }
                .markdown-body pre {
                    background-color: \(darkMode ? "#161b22" : "#f6f8fa");
                }
                .markdown-body pre code {
                    background-color: transparent;
                }
                .markdown-body code {
                    background-color: \(darkMode ? "#343942" : "#eff1f3");
                }
                .hljs {
                    background: \(darkMode ? "#161b22" : "#f6f8fa") !important;
                }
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
