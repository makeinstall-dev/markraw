// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// The QuickLook (Finder spacebar) preview page. Compiled into the extension
/// and the app (so tests can render it); it references the bundled CSS/JS by
/// relative URL, so load it with the bundle's resource directory as base URL.
/// Fully offline: the CSP allows only `file:`/`data:` subresources.
enum QuickLookHTML {
    static func page(markdown: String) -> String {
        let (frontMatter, body) = FrontMatter.split(markdown)
        let escaped = JSEscape.templateLiteral(body)
        let frontMatterHTML = JSEscape.templateLiteral(frontMatter?.html ?? "")

        // Use prefers-color-scheme to auto-match system appearance
        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'self' 'unsafe-inline' file:; style-src 'self' 'unsafe-inline' file:; img-src file: data:; font-src file: data:; connect-src 'none'; base-uri 'none'">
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
                    .front-matter th { color: #59636e; }
                    .front-matter-tag { background-color: #eff1f3; }
                }
                @media (prefers-color-scheme: dark) {
                    html, body { background-color: #0d1117; color: #e6edf3; }
                    .markdown-body { background-color: #0d1117; }
                    .markdown-body pre { background-color: #161b22; }
                    .markdown-body code { background-color: #343942; }
                    .markdown-body pre code { background-color: transparent; }
                    .hljs { background: #161b22 !important; }
                    .front-matter th { color: #9198a1; }
                    .front-matter-tag { background-color: #343942; }
                }
                .markdown-body {
                    box-sizing: border-box;
                    min-width: 200px;
                    max-width: 980px;
                    margin: 0 auto;
                    padding: 24px;
                }
                .markdown-body table.front-matter { display: table; width: 100%; font-size: 0.85em; }
                .markdown-body table.front-matter th { width: 1%; white-space: nowrap; text-align: left; vertical-align: top; }
                .markdown-body table.front-matter td pre { margin: 0; padding: 8px; }
                .front-matter-tag { display: inline-block; margin: 1px 0; padding: 0 8px; border-radius: 2em; }
            </style>
            <script src="marked.min.js"></script>
            <script src="markraw-render.js"></script>
        </head>
        <body>
            <article class="markdown-body" id="content"></article>
            <script>
                marked.setOptions({ gfm: true, breaks: false });
                // Math + mermaid (shared with the app). Libraries load from
                // the bundle's vendor/ folder only when the file uses them;
                // the diagram theme follows the system appearance.
                // Guarded: without markraw-render.js, still show the markdown.
                if (window.MarkrawRender) {
                    MarkrawRender.configure({
                        assetBase: 'vendor/',
                        mermaidTheme: window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'default'
                    });
                    MarkrawRender.install(marked);
                }
                const content = document.getElementById('content');
                content.innerHTML = `\(frontMatterHTML)` + marked.parse(`\(escaped)`);
                hljs.highlightAll();
                if (window.MarkrawRender) MarkrawRender.render(content);
            </script>
        </body>
        </html>
        """
    }
}
