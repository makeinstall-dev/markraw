import AppKit

// MARK: - Markdown Syntax Highlighter

/// Regex-based syntax highlighter for Markdown text.
/// Applies colors to headings, bold, italic, code, links, lists, blockquotes, and rules.
final class SyntaxHighlighter {
    private let themeColors: ThemeColors

    init(themeColors: ThemeColors) {
        self.themeColors = themeColors
    }

    // MARK: - Public

    /// Returns an NSAttributedString with syntax highlighting applied.
    func highlight(_ text: String, font baseFont: NSFont) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: baseFont,
            .foregroundColor: foregroundColor
        ])

        let fullRange = NSRange(location: 0, length: result.length)

        // Order matters: code fences first (so content inside isn't re-highlighted),
        // then inline code, then other patterns.
        highlightCodeFences(in: result, fullRange: fullRange, baseFont: baseFont)
        highlightInlineCode(in: result, fullRange: fullRange, baseFont: baseFont)
        highlightHeadings(in: result, fullRange: fullRange, baseFont: baseFont)
        highlightBold(in: result, fullRange: fullRange, baseFont: baseFont)
        highlightItalic(in: result, fullRange: fullRange, baseFont: baseFont)
        highlightLinks(in: result, fullRange: fullRange)
        highlightListMarkers(in: result, fullRange: fullRange)
        highlightBlockquotes(in: result, fullRange: fullRange)
        highlightHorizontalRules(in: result, fullRange: fullRange)

        return result
    }

    // MARK: - Colors

    private var foregroundColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.9, green: 0.93, blue: 0.95, alpha: 1.0)
            : NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.15, alpha: 1.0)
    }

    private var headingColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.85, green: 0.88, blue: 0.92, alpha: 1.0)
            : NSColor(calibratedRed: 0.1, green: 0.1, blue: 0.12, alpha: 1.0)
    }

    private var codeColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.68, green: 0.74, blue: 0.82, alpha: 1.0)
            : NSColor(calibratedRed: 0.32, green: 0.36, blue: 0.42, alpha: 1.0)
    }

    private var codeBgColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.13, green: 0.15, blue: 0.18, alpha: 1.0)
            : NSColor(calibratedRed: 0.94, green: 0.95, blue: 0.97, alpha: 1.0)
    }

    private var linkColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.34, green: 0.65, blue: 1.0, alpha: 1.0)
            : NSColor(calibratedRed: 0.05, green: 0.38, blue: 0.85, alpha: 1.0)
    }

    private var accentColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.55, green: 0.72, blue: 0.95, alpha: 1.0)
            : NSColor(calibratedRed: 0.15, green: 0.42, blue: 0.75, alpha: 1.0)
    }

    private var secondaryColor: NSColor {
        themeColors.isDark
            ? NSColor(calibratedRed: 0.5, green: 0.55, blue: 0.6, alpha: 1.0)
            : NSColor(calibratedRed: 0.45, green: 0.48, blue: 0.52, alpha: 1.0)
    }

    // MARK: - Patterns

    /// Tracks ranges already styled by code fences/inline code so we skip them.
    private var codeRanges: [NSRange] = []

    private func isInsideCode(_ range: NSRange) -> Bool {
        codeRanges.contains { NSIntersectionRange($0, range).length > 0 }
    }

    // MARK: - Code Fences (``` ... ```)

    private func highlightCodeFences(in text: NSMutableAttributedString, fullRange: NSRange, baseFont: NSFont) {
        codeRanges = []
        let pattern = "(?m)^(`{3,}|~{3,}).*$\\n([\\s\\S]*?)^\\1\\s*$"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)
        let monoFont = NSFont.monospacedSystemFont(ofSize: baseFont.pointSize, weight: .regular)

        for match in matches {
            let range = match.range
            text.addAttributes([
                .font: monoFont,
                .foregroundColor: codeColor,
                .backgroundColor: codeBgColor
            ], range: range)
            codeRanges.append(range)
        }
    }

    // MARK: - Inline Code (`...`)

    private func highlightInlineCode(in text: NSMutableAttributedString, fullRange: NSRange, baseFont: NSFont) {
        let pattern = "(?<!`)`(?!`)(.+?)(?<!`)`(?!`)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)
        let monoFont = NSFont.monospacedSystemFont(ofSize: baseFont.pointSize, weight: .regular)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }
            text.addAttributes([
                .font: monoFont,
                .foregroundColor: codeColor,
                .backgroundColor: codeBgColor
            ], range: range)
            codeRanges.append(range)
        }
    }

    // MARK: - Headings (# ...)

    private func highlightHeadings(in text: NSMutableAttributedString, fullRange: NSRange, baseFont: NSFont) {
        let pattern = "(?m)^(#{1,6})\\s+(.+)$"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }

            let hashRange = match.range(at: 1)
            let level = hashRange.length
            let fontSize = baseFont.pointSize + CGFloat(max(0, 4 - level)) * 1.5
            let boldFont = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .bold)

            text.addAttributes([
                .font: boldFont,
                .foregroundColor: headingColor
            ], range: range)
        }
    }

    // MARK: - Bold (**..** or __..__)

    private func highlightBold(in text: NSMutableAttributedString, fullRange: NSRange, baseFont: NSFont) {
        let pattern = "(\\*\\*|__)(.+?)(\\1)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)
        let boldFont = NSFont.monospacedSystemFont(ofSize: baseFont.pointSize, weight: .bold)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }
            text.addAttribute(.font, value: boldFont, range: range)
        }
    }

    // MARK: - Italic (*..* or _.._ — not bold)

    private func highlightItalic(in text: NSMutableAttributedString, fullRange: NSRange, baseFont: NSFont) {
        let pattern = "(?<!\\*|_)(\\*|_)(?!\\1)(.+?)(?<!\\*|_)\\1(?!\\*|_)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)
        let italicFont = NSFontManager.shared.convert(baseFont, toHaveTrait: .italicFontMask)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }
            text.addAttribute(.font, value: italicFont, range: range)
        }
    }

    // MARK: - Links [text](url)

    private func highlightLinks(in text: NSMutableAttributedString, fullRange: NSRange) {
        let pattern = "\\[([^\\]]+)\\]\\(([^)]+)\\)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }
            text.addAttributes([
                .foregroundColor: linkColor,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ], range: range)
        }
    }

    // MARK: - List Markers (- , * , + , 1. etc.)

    private func highlightListMarkers(in text: NSMutableAttributedString, fullRange: NSRange) {
        let pattern = "(?m)^(\\s*)([-*+]|\\d+\\.)\\s"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)

        for match in matches {
            let markerRange = match.range(at: 2)
            guard !isInsideCode(markerRange) else { continue }
            text.addAttribute(.foregroundColor, value: accentColor, range: markerRange)
        }
    }

    // MARK: - Blockquotes (> ...)

    private func highlightBlockquotes(in text: NSMutableAttributedString, fullRange: NSRange) {
        let pattern = "(?m)^(\\s*>+)(.*)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }
            text.addAttribute(.foregroundColor, value: secondaryColor, range: range)
        }
    }

    // MARK: - Horizontal Rules (---, ***, ___)

    private func highlightHorizontalRules(in text: NSMutableAttributedString, fullRange: NSRange) {
        let pattern = "(?m)^\\s*([-*_])\\s*\\1\\s*\\1[\\s\\1]*$"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: text.string, options: [], range: fullRange)

        for match in matches {
            let range = match.range
            guard !isInsideCode(range) else { continue }
            text.addAttribute(.foregroundColor, value: secondaryColor, range: range)
        }
    }
}
