// SPDX-License-Identifier: GPL-3.0-or-later

import Cocoa
import Quartz
import WebKit

class PreviewViewController: NSViewController, QLPreviewingController {

    private var webView: WKWebView!

    override func loadView() {
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        webView.setValue(false, forKey: "drawsBackground")
        self.view = webView
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        do {
            let markdown = try String(contentsOf: url, encoding: .utf8)
            let html = buildHTML(markdown: markdown)
            webView.loadHTMLString(html, baseURL: Bundle.main.resourceURL)
            handler(nil)
        } catch {
            handler(error)
        }
    }

    private func buildHTML(markdown: String) -> String {
        let escaped = markdown
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "</script>", with: "<\\/script>")

        // Use prefers-color-scheme to auto-match system appearance
        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'self' 'unsafe-inline' file:; style-src 'self' 'unsafe-inline' file:; img-src file: data: https: http:; font-src file: data: https:; connect-src 'none'; base-uri 'none'">
            <link rel="stylesheet" href="github-markdown.css">
            <link rel="stylesheet" href="github-highlight.css"
                  media="(prefers-color-scheme: light)">
            <link rel="stylesheet" href="github-highlight-dark.css"
                  media="(prefers-color-scheme: dark)">
            <script src="highlight.min.js"></script>
            <style>
                :root {
                    color-scheme: light dark;
                }
                html, body {
                    margin: 0;
                    padding: 0;
                }
                @media (prefers-color-scheme: light) {
                    html, body { background-color: #ffffff; color: #1f2328; }
                    .markdown-body { background-color: #ffffff; }
                    .markdown-body pre { background-color: #f6f8fa; }
                    .markdown-body code { background-color: #eff1f3; }
                    .markdown-body pre code { background-color: transparent; }
                    .hljs { background: #f6f8fa !important; }
                }
                @media (prefers-color-scheme: dark) {
                    html, body { background-color: #0d1117; color: #e6edf3; }
                    .markdown-body { background-color: #0d1117; }
                    .markdown-body pre { background-color: #161b22; }
                    .markdown-body code { background-color: #343942; }
                    .markdown-body pre code { background-color: transparent; }
                    .hljs { background: #161b22 !important; }
                }
                .markdown-body {
                    box-sizing: border-box;
                    min-width: 200px;
                    max-width: 980px;
                    margin: 0 auto;
                    padding: 24px;
                }
            </style>
            <script src="marked.min.js"></script>
        </head>
        <body>
            <article class="markdown-body" id="content"></article>
            <script>
                marked.setOptions({ gfm: true, breaks: false });
                document.getElementById('content').innerHTML = marked.parse(`\(escaped)`);
                hljs.highlightAll();
            </script>
        </body>
        </html>
        """
    }
}
