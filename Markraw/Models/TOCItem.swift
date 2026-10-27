// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// A table-of-contents entry parsed from markdown headings. The Swift parser
/// here mirrors the GitHub-style heading slugs produced by the marked.js
/// renderer in the HTML template, and skips front matter and fenced code blocks.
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

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Track fenced code blocks (``` or ~~~)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                inCodeBlock.toggle()
                continue
            }
            guard !inCodeBlock else { continue }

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
