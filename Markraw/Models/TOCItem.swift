// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// A table-of-contents entry parsed from markdown headings. The Swift parser
/// here mirrors the GitHub-style heading slugs produced by the marked.js
/// renderer in the HTML template, and skips fenced code blocks.
struct TOCItem: Identifiable {
    let id = UUID()
    let level: Int
    let text: String
    let slug: String

    static func extract(from markdown: String) -> [TOCItem] {
        let lines = markdown.components(separatedBy: .newlines)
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
            let text = rest.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }
            let slug = TOCItem.slugify(text)
            results.append(TOCItem(level: level, text: text, slug: slug))
        }
        return results
    }

    static func slugify(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "[^\\w\\s-]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
            .replacingOccurrences(of: "-+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }
}
