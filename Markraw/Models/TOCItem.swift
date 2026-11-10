// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// A table-of-contents entry parsed from markdown headings. The Swift parser
/// here mirrors the GitHub-style heading slugs produced by the marked.js
/// renderer in the HTML template, and skips front matter, fenced code blocks
/// and `$$` display-math blocks.
struct TOCItem: Identifiable {
    let id = UUID()
    let level: Int
    let text: String
    let slug: String

    static func extract(from markdown: String) -> [TOCItem] {
        // Front matter isn't rendered as markdown, so a `# comment` in it
        // must not become a heading.
        let lines = FrontMatter.split(markdown).body.components(separatedBy: .newlines)
        var results: [TOCItem] = []
        var inCodeBlock = false
        var skipThrough = -1

        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Inside a $$ display-math block (see markraw-render.js).
            if index <= skipThrough { continue }

            // Track fenced code blocks (``` or ~~~)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                continue
            }
            guard !inCodeBlock else { continue }

            if let end = mathBlockEnd(startingAt: index, in: lines) {
                skipThrough = end
                continue
            }

            guard trimmed.hasPrefix("#"), !trimmed.hasPrefix("#!") else { continue }
            let hashes = trimmed.prefix(while: { $0 == "#" })
            let level = hashes.count
            guard level >= 1, level <= 6 else { continue }
            let rest = trimmed.dropFirst(level)
            // Must have a space after the hashes
            guard rest.hasPrefix(" ") else { continue }
            let headingText = rest.trimmingCharacters(in: .whitespaces)
            guard !headingText.isEmpty else { continue }
            let slug = TOCItem.slugify(headingText)
            results.append(TOCItem(level: level, text: headingText, slug: slug))
        }
        return results
    }

    /// If a `$$` display-math block starts on `lines[start]`, the index of its
    /// closing line. Mirrors the block rule in markraw-render.js: opens with
    /// `$$` (up to 3 spaces of indent), closes with `$$` at the end of a line,
    /// and never spans a blank line — so an unclosed `$$` hides nothing.
    static func mathBlockEnd(startingAt start: Int, in lines: [String]) -> Int? {
        let first = lines[start]
        let indent = first.prefix(while: { $0 == " " }).count
        guard indent <= 3 else { return nil }
        let opened = first.dropFirst(indent)
        guard opened.hasPrefix("$$") else { return nil }
        var rest = String(opened.dropFirst(2))
        var index = start
        var hasTeX = false
        while true {
            let line = rest.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            // Like the renderer, TeX can't contain an unescaped `$`.
            let unescaped = line.replacingOccurrences(of: "\\$", with: "")
            if let close = unescaped.range(of: "$$") {
                // Closing $$ must end the line and enclose some TeX.
                guard close.upperBound == unescaped.endIndex,
                      !unescaped[..<close.lowerBound].contains("$") else { return nil }
                hasTeX = hasTeX || !unescaped[..<close.lowerBound].trimmingCharacters(in: .whitespaces).isEmpty
                return hasTeX ? index : nil
            }
            guard !unescaped.contains("$") else { return nil }
            hasTeX = hasTeX || !line.isEmpty
            index += 1
            guard index < lines.count,
                  !lines[index].trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            rest = lines[index]
        }
    }

    /// GitHub-style heading slug. Mirrors the marked.js renderer in
    /// `HTMLRenderer` (and github-slugger): lowercase, strip everything that
    /// isn't a unicode letter, number, underscore, space, or hyphen, then
    /// spaces → hyphens. Consecutive dashes are NOT collapsed (so "a — b"
    /// → "a--b"), and accented letters are KEPT (so "Placa-mãe" → "placa-mãe"),
    /// matching the anchor links users write by hand. Markdown inline syntax
    /// (links/images/emphasis/code) is stripped first so the slug is derived
    /// from the heading's *rendered text*, not its raw source.
    static func slugify(_ text: String) -> String {
        let stripped = text
            // [text](url) / ![alt](url) -> text/alt
            .replacingOccurrences(of: "!?\\[([^\\]]*)\\]\\([^)]*\\)",
                                 with: "$1", options: .regularExpression)
            // emphasis (asterisks only) / inline code / strikethrough markers.
            // Underscores are intentionally NOT stripped: they are word chars
            // and literal underscores in headings like "my_variable" are more
            // common than _emphasis_ in headings.
            .replacingOccurrences(of: "[*`~]", with: "", options: .regularExpression)
        return stripped
            .lowercased()
            .replacingOccurrences(of: "[^\\p{L}\\p{N}_ -]", with: "",
                                 options: .regularExpression)
            .replacingOccurrences(of: " ", with: "-")
    }
}
