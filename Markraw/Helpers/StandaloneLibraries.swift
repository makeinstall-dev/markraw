// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// The bundled Mermaid/KaTeX code an exported (standalone) HTML file needs.
///
/// In the app the page loads these lazily from the `markraw-preview://assets`
/// host, which doesn't exist in a browser; an export must be self-contained,
/// so the libraries the document uses are inlined into it instead — KaTeX's
/// fonts as base64 `data:` URIs. A document with neither math nor a diagram
/// gets nothing extra.
///
/// Detection here is a superset of what `markraw-render.js` renders (it may
/// over-include, e.g. `$x$` inside a code span, which only costs file size),
/// so an export never lacks a library its page needs.
enum StandaloneLibraries {
    static func usesMermaid(_ markdown: String) -> Bool {
        markdown.range(of: #"(?mi)^[ \t>]*(`{3,}|~{3,})[ \t]*mermaid\b"#, options: .regularExpression) != nil
    }

    static func usesMath(_ markdown: String) -> Bool {
        // ```math fence
        if markdown.range(of: #"(?mi)^[ \t>]*(`{3,}|~{3,})[ \t]*math\b"#, options: .regularExpression) != nil {
            return true
        }
        // $$…$$, $`…`$, or $…$ with no space after the opening `$` and no
        // digit after the closing one. (The renderer also rejects a space
        // before the closing `$`; not checking that here keeps this a
        // superset, so "costs $5 and $10" still detects nothing.)
        let patterns = [
            #"\$\$(?:\\[\s\S]|[^\\$])+?\$\$"#,
            #"\$(`+)[\s\S]+?\1\$"#,
            #"\$(?![\s$])(?:\\[\s\S]|[^\\$])+\$(?!\d)"#,
        ]
        return patterns.contains { markdown.range(of: $0, options: .regularExpression) != nil }
    }

    /// `<style>`/`<script>` tags to put in the export's `<head>`, or "".
    static func inlined(for markdown: String, assetsRoot: URL? = PreviewSchemeHandler.bundledAssetsRoot) -> String {
        guard let assetsRoot else { return "" }
        var parts: [String] = []
        if usesMath(markdown) {
            let css = read(assetsRoot.appendingPathComponent("katex/katex.min.css"))
            let fontsDir = assetsRoot.appendingPathComponent("katex/fonts")
            parts.append("<style>\(styleSafe(inlineFonts(in: css, fontsDir: fontsDir)))</style>")
            parts.append("<script>\(scriptSafe(read(assetsRoot.appendingPathComponent("katex/katex.min.js"))))</script>")
        }
        if usesMermaid(markdown) {
            parts.append("<script>\(scriptSafe(read(assetsRoot.appendingPathComponent("mermaid.min.js"))))</script>")
        }
        return parts.joined(separator: "\n")
    }

    /// Rewrites each `@font-face` source list to just its woff2, embedded as a
    /// `data:` URI (only woff2 files are bundled, so the woff/ttf fallbacks
    /// would be dead links in the exported file).
    static func inlineFonts(in css: String, fontsDir: URL) -> String {
        let pattern = #"url\(fonts/([A-Za-z0-9_-]+)\.woff2\) format\("woff2"\)(?:,url\([^)]*\) format\("[^"]*"\))*"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return css }
        let ns = css as NSString
        var result = ""
        var last = 0
        for match in regex.matches(in: css, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: last, length: match.range.location - last))
            let name = ns.substring(with: match.range(at: 1))
            if let data = try? Data(contentsOf: fontsDir.appendingPathComponent("\(name).woff2")) {
                result += "url(data:font/woff2;base64,\(data.base64EncodedString())) format(\"woff2\")"
            } else {
                result += ns.substring(with: match.range)
            }
            last = match.range.location + match.range.length
        }
        result += ns.substring(from: last)
        return result
    }

    /// Code placed inside `<script>` must not contain `</script` (it would end
    /// the element early), and `<!--` can push the HTML parser into its
    /// escaped script states; `<\/` and `<\!` mean the same to JavaScript in
    /// strings and (non-`u`) regexes, which is where minified code has them.
    static func scriptSafe(_ js: String) -> String {
        js.replacingOccurrences(of: "</script", with: "<\\/script", options: .caseInsensitive)
            .replacingOccurrences(of: "<!--", with: "<\\!--")
    }

    /// Same for `<style>`: `\3c` is the CSS escape for `<`.
    static func styleSafe(_ css: String) -> String {
        css.replacingOccurrences(of: "</style", with: "\\3c/style", options: .caseInsensitive)
    }

    private static func read(_ url: URL) -> String {
        (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
