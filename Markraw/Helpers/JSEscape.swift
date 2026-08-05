// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Escapes strings interpolated into JavaScript source — the inline `<script>`
/// template literals in the generated HTML page and the single-quoted string
/// arguments passed to `evaluateJavaScript`. Every interpolation of untrusted
/// text (markdown content, file paths, search queries, anchor ids) must go
/// through one of these; raw interpolation is script injection (a directory
/// named `` foo`+alert(1)+`bar `` would execute).
enum JSEscape {
    /// For interpolation inside a JS template literal (`` `...` ``) that itself
    /// lives in an inline `<script>` block. Backslash must be escaped first.
    /// `</` becomes `<\/` so content can never close the surrounding script
    /// tag (the HTML parser ends a script block at `</script` even mid-string);
    /// U+2028/U+2029 are line terminators in JS source and must not appear raw.
    static func templateLiteral(_ string: String) -> String {
        string
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "</", with: "<\\/")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }

    /// For interpolation inside a single-quoted JS string passed to
    /// `evaluateJavaScript`. Unlike template literals, plain strings can't
    /// contain raw newlines, so those are escaped too.
    static func singleQuoted(_ string: String) -> String {
        string
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "</", with: "<\\/")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
}
