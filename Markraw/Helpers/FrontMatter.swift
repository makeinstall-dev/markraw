// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// A YAML front matter block at the very top of a markdown file:
///
///     ---
///     title: My note
///     tags: [swift, macos]
///     ---
///
/// marked.js has no notion of front matter — it renders the opening `---` as a
/// rule and turns the last key line into a setext `<h2>` — so the renderers
/// split it off here and show it as a metadata table instead. This is a
/// deliberately small YAML subset (no YAML library is bundled): top-level
/// `key: value` scalars, inline `[a, b]` and block `- item` lists, and `|`/`>`
/// block scalars. Anything more structured (nested maps, lists of maps) keeps
/// its raw YAML text and is shown verbatim. Shared with the QuickLook extension.
struct FrontMatter: Equatable {
    enum Value: Equatable {
        case scalar(String)
        case list([String])
        /// Nested YAML we don't interpret; shown as-is (de-indented).
        case raw(String)
    }

    struct Entry: Equatable {
        let key: String
        let value: Value
    }

    /// The parsed top-level entries, in file order. Empty when the block's
    /// content isn't key/value YAML; see `raw`.
    let entries: [Entry]
    /// The text between the fences, verbatim.
    let raw: String

    /// Split `markdown` into its front matter (if any) and the remaining body.
    /// The block must open with `---` on the first line and close with `---`
    /// or `...`; otherwise the whole input is returned as the body.
    static func split(_ markdown: String) -> (frontMatter: FrontMatter?, body: String) {
        var text = Substring(markdown)
        if text.hasPrefix("\u{FEFF}") { text = text.dropFirst() }

        // "\r\n" is a single Character in Swift, so it must be matched as such.
        var lines = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" })
        guard let first = lines.first, isFence(first, allowDots: false) else {
            return (nil, markdown)
        }
        guard let closeIndex = lines.indices.dropFirst().first(where: { isFence(lines[$0], allowDots: true) }) else {
            return (nil, markdown)
        }

        let raw = lines[1..<closeIndex].joined(separator: "\n")
        lines.removeSubrange(0...closeIndex)
        let body = lines.joined(separator: "\n")
        return (FrontMatter(entries: parseEntries(raw), raw: raw), body)
    }

    private static func isFence(_ line: Substring, allowDots: Bool) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed == "---" || (allowDots && trimmed == "...")
    }

    // MARK: - Parsing

    private static func parseEntries(_ raw: String) -> [Entry] {
        let lines = raw.components(separatedBy: "\n")
        var entries: [Entry] = []
        var i = 0

        while i < lines.count {
            let line = lines[i]
            i += 1
            if isBlankOrComment(line) { continue }
            // A top-level line that isn't `key: …` means this isn't the
            // key/value YAML we understand (e.g. a top-level list).
            guard indentation(of: line) == 0, let colon = keyColon(in: line) else { return [] }

            let key = unquote(String(line[..<colon]).trimmingCharacters(in: .whitespaces))
            let inline = stripComment(String(line[line.index(after: colon)...]))
                .trimmingCharacters(in: .whitespaces)

            // Collect the indented (or `- ` list) continuation lines.
            var block: [String] = []
            while i < lines.count {
                let next = lines[i]
                let trimmed = next.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || indentation(of: next) > 0 || trimmed.hasPrefix("- ") || trimmed == "-" {
                    block.append(next)
                    i += 1
                } else {
                    break
                }
            }
            while let last = block.last, last.trimmingCharacters(in: .whitespaces).isEmpty {
                block.removeLast()
            }

            entries.append(Entry(key: key, value: value(inline: inline, block: block)))
        }
        return entries
    }

    private static func value(inline: String, block: [String]) -> Value {
        if inline.hasPrefix("|") || inline.hasPrefix(">") {
            let text = dedent(block)
            if inline.hasPrefix(">") {
                // Folded: single newlines become spaces, blank lines stay breaks.
                let paragraphs = text.components(separatedBy: "\n\n")
                    .map { $0.components(separatedBy: "\n").joined(separator: " ") }
                return .scalar(paragraphs.joined(separator: "\n"))
            }
            return .scalar(text)
        }

        if !inline.isEmpty {
            if inline.hasPrefix("["), inline.hasSuffix("]") {
                let inner = inline.dropFirst().dropLast()
                let items = splitFlowList(String(inner)).map { unquote($0) }.filter { !$0.isEmpty }
                return .list(items)
            }
            if inline.hasPrefix("{") || !block.isEmpty {
                return .raw(([inline] + block).joined(separator: "\n"))
            }
            return .scalar(unquote(inline))
        }

        let content = block.filter { !isBlankOrComment($0) }
        if content.isEmpty { return .scalar("") }

        // A simple list: every item is `- scalar` at the same indentation.
        let baseIndent = indentation(of: content[0])
        let items = content.compactMap { line -> String? in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard indentation(of: line) == baseIndent, trimmed.hasPrefix("-") else { return nil }
            let item = stripComment(String(trimmed.dropFirst())).trimmingCharacters(in: .whitespaces)
            // `- key: value` is a list of maps — not a simple list.
            guard keyColon(in: item) == nil, !item.hasPrefix("["), !item.hasPrefix("{") else { return nil }
            return unquote(item)
        }
        if items.count == content.count { return .list(items) }

        // Indented plain scalar continued over several lines.
        if content.allSatisfy({ keyColon(in: $0.trimmingCharacters(in: .whitespaces)) == nil && !$0.trimmingCharacters(in: .whitespaces).hasPrefix("-") }) {
            return .scalar(content.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " "))
        }
        return .raw(dedent(block))
    }

    /// The index of the `:` that ends a mapping key: the first colon outside
    /// quotes that is followed by whitespace or end of line (so `https://x`
    /// and `12:30` in plain values don't count).
    private static func keyColon(in line: String) -> String.Index? {
        var quote: Character?
        var index = line.startIndex
        while index < line.endIndex {
            let ch = line[index]
            if let q = quote {
                if ch == q { quote = nil }
            } else if ch == "\"" || ch == "'" {
                if index == line.startIndex { quote = ch }
            } else if ch == "#" {
                return nil
            } else if ch == ":" {
                let after = line.index(after: index)
                if after == line.endIndex || line[after] == " " || line[after] == "\t" {
                    return index == line.startIndex ? nil : index
                }
            }
            index = line.index(after: index)
        }
        return nil
    }

    /// Split a flow sequence body (`a, "b, c", d`) on top-level commas.
    private static func splitFlowList(_ s: String) -> [String] {
        var items: [String] = []
        var current = ""
        var quote: Character?
        var depth = 0
        for ch in s {
            if let q = quote {
                if ch == q { quote = nil }
            } else if ch == "\"" || ch == "'" {
                quote = ch
            } else if ch == "[" || ch == "{" {
                depth += 1
            } else if ch == "]" || ch == "}" {
                depth -= 1
            } else if ch == ",", depth == 0 {
                items.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
                continue
            }
            current.append(ch)
        }
        items.append(current.trimmingCharacters(in: .whitespaces))
        return items
    }

    /// Drop a trailing ` # comment` from an unquoted value.
    private static func stripComment(_ s: String) -> String {
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("\"") || trimmed.hasPrefix("'") { return s }
        if trimmed.hasPrefix("#") { return "" }
        if let range = s.range(of: " #") { return String(s[..<range.lowerBound]) }
        return s
    }

    private static func unquote(_ s: String) -> String {
        guard s.count >= 2, let first = s.first, first == s.last, first == "\"" || first == "'" else { return s }
        let inner = String(s.dropFirst().dropLast())
        return first == "'"
            ? inner.replacingOccurrences(of: "''", with: "'")
            : inner.replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\\\", with: "\\")
    }

    private static func indentation(of line: String) -> Int {
        line.prefix(while: { $0 == " " || $0 == "\t" }).count
    }

    private static func isBlankOrComment(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed.hasPrefix("#")
    }

    private static func dedent(_ lines: [String]) -> String {
        let indents = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.map(indentation(of:))
        let common = indents.min() ?? 0
        return lines.map { String($0.dropFirst(min(common, indentation(of: $0)))) }.joined(separator: "\n")
    }

    // MARK: - HTML

    /// The front matter as an HTML table (or a YAML code block when the
    /// content isn't key/value pairs). All text is HTML-escaped.
    var html: String {
        guard !entries.isEmpty else {
            guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "" }
            return "<pre class=\"front-matter-raw\"><code class=\"language-yaml\">\(Self.escape(raw))</code></pre>"
        }
        let rows = entries.map { entry -> String in
            "<tr><th>\(Self.escape(entry.key))</th><td>\(Self.cellHTML(entry.value))</td></tr>"
        }
        return "<table class=\"front-matter\"><tbody>\(rows.joined())</tbody></table>"
    }

    private static func cellHTML(_ value: Value) -> String {
        switch value {
        case .scalar(let s):
            return escape(s).replacingOccurrences(of: "\n", with: "<br>")
        case .list(let items):
            return items.map { "<span class=\"front-matter-tag\">\(escape($0))</span>" }.joined(separator: " ")
        case .raw(let s):
            return "<pre><code class=\"language-yaml\">\(escape(s))</code></pre>"
        }
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
