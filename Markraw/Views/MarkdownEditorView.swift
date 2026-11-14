// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit
import Combine

// MARK: - Markdown Editor View

struct MarkdownEditorView: NSViewRepresentable {
    @Binding var text: String
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("editorFontSize") private var editorFontSize: Double = 13
    var searchQuery: String = ""
    /// The document being edited. The editor's NSTextView is reused across
    /// tabs, so search keeps its active match only within one document.
    var documentURL: URL? = nil
    var searchNavigation: SearchNavigation = .idle
    var onMatchUpdate: ((Int, Int) -> Void)? = nil

    private var isDark: Bool { colorScheme == .dark }
    /// Base editor font size in points (driven by the editorFontSize setting).
    var fontSize: CGFloat { CGFloat(editorFontSize) }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let textView = NSTextView()
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.usesFindBar = false

        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        textView.font = font
        textView.typingAttributes = [.font: font, .foregroundColor: NSColor.textColor]

        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 16, height: 16)

        textView.delegate = context.coordinator
        context.coordinator.textView = textView

        scrollView.documentView = textView

        context.coordinator.applyAppearance(isDark: isDark)
        applyText(to: textView, context: context)

        // Focus the editor
        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let coordinator = context.coordinator
        coordinator.parent = self

        // Only update appearance when dark/light mode changes
        if isDark != coordinator.isDark {
            coordinator.applyAppearance(isDark: isDark)
        }

        // Re-apply the base font (and re-highlight) when the font size changes.
        if fontSize != coordinator.lastFontSize {
            coordinator.lastFontSize = fontSize
            let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
            textView.font = font
            textView.typingAttributes[.font] = font
            coordinator.applySyntaxHighlighting()
        }

        let textChanged = !coordinator.isUpdatingFromTextView && textView.string != text
        if textChanged {
            applyText(to: textView, context: context)
        }
        coordinator.updateSearch(query: searchQuery, document: documentURL, textChanged: textChanged)

        // Next/prev match requests from the toolbar field.
        if searchNavigation.token != coordinator.currentSearchNavToken
            && searchNavigation.token > 0 {
            coordinator.currentSearchNavToken = searchNavigation.token
            switch searchNavigation.direction {
            case .next:
                coordinator.nextMatch()
            case .prev:
                coordinator.prevMatch()
            }
        }
    }

    // MARK: - Helpers

    private func applyText(to textView: NSTextView, context: Context) {
        let coordinator = context.coordinator
        let selectedRange = textView.selectedRange()

        coordinator.isApplyingExternalUpdate = true
        textView.string = text
        coordinator.applyBaseTextColor()
        coordinator.applySyntaxHighlighting()
        coordinator.isApplyingExternalUpdate = false
        coordinator.searchMatchesStale = true

        let maxLocation = (textView.string as NSString).length
        let clampedLocation = min(selectedRange.location, maxLocation)
        let clampedLength = min(selectedRange.length, maxLocation - clampedLocation)
        textView.setSelectedRange(NSRange(location: clampedLocation, length: clampedLength))
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MarkdownEditorView
        weak var textView: NSTextView?
        var isUpdatingFromTextView = false
        var isApplyingExternalUpdate = false
        /// The appearance last applied by `applyAppearance(isDark:)`; nil
        /// until the first apply. Highlighting and typing use its palette.
        private(set) var isDark: Bool?
        private var colors: EditorSyntaxColors { EditorSyntaxColors(isDark: isDark ?? false) }
        var lastFontSize: CGFloat
        /// Set true when the editor text changes (typing or external update) so
        /// the next `updateNSView` re-runs search highlighting. Without this,
        /// `applySearchHighlighting` would run on every update and reset the
        /// active match index to 0.
        var searchMatchesStale = true

        private var debounceTimer: Timer?
        private var highlightDebounceTimer: Timer?

        init(parent: MarkdownEditorView) {
            self.parent = parent
            self.lastFontSize = parent.fontSize
        }

        func textDidChange(_ notification: Notification) {
            guard !isApplyingExternalUpdate else { return }
            guard let textView = notification.object as? NSTextView else { return }

            // Reset typing attributes to base font
            let baseFont = NSFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular)
            textView.typingAttributes = [.font: baseFont, .foregroundColor: colors.text]

            // Debounce binding update
            debounceTimer?.invalidate()
            debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { [weak self] _ in
                guard let self else { return }
                self.isUpdatingFromTextView = true
                self.parent.text = textView.string
                self.isUpdatingFromTextView = false
            }

            // Debounce syntax highlighting
            highlightDebounceTimer?.invalidate()
            highlightDebounceTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: false) { [weak self] _ in
                self?.applySyntaxHighlighting()
            }

            // The search matches are now stale — re-highlight on the next
            // updateNSView pass so activeMatchIndex isn't left pointing at a
            // range that no longer exists.
            searchMatchesStale = true
        }

        private var searchMatches: [NSRange] = []
        private(set) var activeMatchIndex: Int = -1
        var lastSearchQuery: String = ""
        /// The document the current matches belong to.
        private(set) var lastSearchDocument: URL?

        /// Whether re-highlighting keeps the active match (by index, clamped)
        /// without scrolling: only for the same query in the same document —
        /// typing, or a reload from disk (as the preview does). A new query or
        /// another document (a tab switch reuses this text view) starts at the
        /// first match and scrolls to it, like the preview's fresh search.
        static func preservesActiveMatch(query: String, lastQuery: String,
                                         document: URL?, lastDocument: URL?) -> Bool {
            query == lastQuery && document == lastDocument
        }

        /// Re-run search highlighting only when the query, the document or the
        /// text changed — not on every updateNSView (which fires again when we
        /// report the new active index back to BrowserView).
        func updateSearch(query: String, document: URL?, textChanged: Bool) {
            let documentChanged = document != lastSearchDocument
            guard query != lastSearchQuery || documentChanged || textChanged || searchMatchesStale else { return }
            let preserve = Self.preservesActiveMatch(query: query, lastQuery: lastSearchQuery,
                                                     document: document, lastDocument: lastSearchDocument)
            lastSearchDocument = document
            applySearchHighlighting(query: query, preserveActive: preserve)
        }
        var currentSearchNavToken: Int = 0

        private var inactiveHighlightColor: NSColor {
            NSColor.systemYellow.withAlphaComponent(0.4)
        }
        private var activeHighlightColor: NSColor {
            NSColor.systemOrange.withAlphaComponent(0.75)
        }

        /// - Parameter preserveActive: re-highlighting the same query after a
        ///   text change: keep the active match's index (clamped to the new
        ///   count) and don't scroll. Otherwise activate and reveal the first.
        func applySearchHighlighting(query: String, preserveActive: Bool = false) {
            guard let textView, let layoutManager = textView.layoutManager else { return }

            let fullRange = NSRange(location: 0, length: (textView.string as NSString).length)

            layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)

            lastSearchQuery = query

            let trimmed = query.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else {
                searchMatches = []
                activeMatchIndex = -1
                reportMatchUpdate()
                searchMatchesStale = false
                return
            }

            let text = textView.string as NSString
            var matches: [NSRange] = []
            var searchRange = NSRange(location: 0, length: text.length)

            while searchRange.location < text.length {
                let foundRange = text.range(of: trimmed, options: String.searchFoldingOptions, range: searchRange)
                guard foundRange.location != NSNotFound else { break }

                matches.append(foundRange)
                layoutManager.addTemporaryAttribute(.backgroundColor, value: inactiveHighlightColor, forCharacterRange: foundRange)

                searchRange.location = foundRange.location + foundRange.length
                searchRange.length = text.length - searchRange.location
            }

            searchMatches = matches
            activeMatchIndex = Self.activeIndex(previous: activeMatchIndex, count: matches.count,
                                                preserve: preserveActive)

            if activeMatchIndex >= 0 {
                let active = matches[activeMatchIndex]
                layoutManager.addTemporaryAttribute(.backgroundColor, value: activeHighlightColor, forCharacterRange: active)
                if !preserveActive { textView.scrollRangeToVisible(active) }
            }
            reportMatchUpdate()
            searchMatchesStale = false
        }

        /// The active match after re-highlighting `count` matches: the first,
        /// or (preserving) the previous index clamped to the new count.
        static func activeIndex(previous: Int, count: Int, preserve: Bool) -> Int {
            guard count > 0 else { return -1 }
            return preserve ? min(max(previous, 0), count - 1) : 0
        }

        func nextMatch() {
            guard let textView, let layoutManager = textView.layoutManager,
                  !searchMatches.isEmpty else { return }
            let prev = activeMatchIndex
            activeMatchIndex = (activeMatchIndex + 1) % searchMatches.count
            applyActiveHighlight(prev: prev, layoutManager: layoutManager, textView: textView)
        }

        func prevMatch() {
            guard let textView, let layoutManager = textView.layoutManager,
                  !searchMatches.isEmpty else { return }
            let prev = activeMatchIndex
            activeMatchIndex = (activeMatchIndex - 1 + searchMatches.count) % searchMatches.count
            applyActiveHighlight(prev: prev, layoutManager: layoutManager, textView: textView)
        }

        private func applyActiveHighlight(prev: Int, layoutManager: NSLayoutManager, textView: NSTextView) {
            if prev >= 0 && prev < searchMatches.count {
                layoutManager.addTemporaryAttribute(.backgroundColor, value: inactiveHighlightColor, forCharacterRange: searchMatches[prev])
            }
            let active = searchMatches[activeMatchIndex]
            layoutManager.addTemporaryAttribute(.backgroundColor, value: activeHighlightColor, forCharacterRange: active)
            textView.scrollRangeToVisible(active)
            reportMatchUpdate()
        }

        private func reportMatchUpdate() {
            let count = searchMatches.count
            let active = activeMatchIndex
            DispatchQueue.main.async { [weak self] in
                self?.parent.onMatchUpdate?(count, active)
            }
        }

        // Compiled once — these run on every highlight pass (200ms debounce),
        // so recompiling per call is wasted work. Patterns are literals, so
        // `try!` can only fail at first use in development.
        private static let codeFenceRegex = try! NSRegularExpression(pattern: "^(`{3,}|~{3,}).*$\\n([\\s\\S]*?)^\\1\\s*$", options: [.anchorsMatchLines])
        private static let headingRegex = try! NSRegularExpression(pattern: "^(#{1,6})\\s+(.+)$", options: .anchorsMatchLines)
        private static let boldRegex = try! NSRegularExpression(pattern: "(\\*\\*|__)(.*?)\\1", options: [])
        private static let italicRegex = try! NSRegularExpression(pattern: "(?<!\\*)\\*(?!\\*)(.*?)(?<!\\*)\\*(?!\\*)|(?<!_)_(?!_)(.*?)(?<!_)_(?!_)", options: [])
        private static let inlineCodeRegex = try! NSRegularExpression(pattern: "`([^`]+)`", options: [])
        private static let linkRegex = try! NSRegularExpression(pattern: "\\[([^\\]]+)\\]\\(([^)]+)\\)", options: [])
        private static let listMarkerRegex = try! NSRegularExpression(pattern: "^(\\s*)([-*+]|\\d+\\.)\\s", options: .anchorsMatchLines)
        private static let blockquoteRegex = try! NSRegularExpression(pattern: "^>\\s?(.*)$", options: .anchorsMatchLines)
        private static let horizontalRuleRegex = try! NSRegularExpression(pattern: "^(---+|\\*\\*\\*+|___+)\\s*$", options: .anchorsMatchLines)

        /// Applies the light or dark palette: background, caret, typing
        /// attributes, the body text color already in the text storage, and
        /// the syntax highlighting. Setting only the typing attributes would
        /// leave the loaded text in the previous theme's color, since
        /// highlighting colors only the marked-up spans.
        func applyAppearance(isDark: Bool) {
            self.isDark = isDark
            guard let textView else { return }
            let colors = self.colors
            textView.backgroundColor = colors.background
            textView.insertionPointColor = colors.caret
            textView.enclosingScrollView?.backgroundColor = colors.background
            let font = NSFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular)
            textView.typingAttributes = [.font: font, .foregroundColor: colors.text]
            applyBaseTextColor()
            applySyntaxHighlighting()
        }

        /// Sets the body text color on the whole text storage. An attribute
        /// change on the storage registers no undo.
        func applyBaseTextColor() {
            guard let storage = textView?.textStorage, storage.length > 0 else { return }
            storage.beginEditing()
            storage.addAttribute(.foregroundColor, value: colors.text,
                                 range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }

        func applySyntaxHighlighting() {
            guard let textView, let layoutManager = textView.layoutManager else { return }

            let fullRange = NSRange(location: 0, length: (textView.string as NSString).length)
            let text = textView.string

            // Clear previous highlighting (no backgroundColor — avoids blink)
            layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)
            layoutManager.removeTemporaryAttribute(.font, forCharacterRange: fullRange)

            let baseFont = NSFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular)
            let nsText = text as NSString

            // Simple, fixed color palette for light/dark
            let colors = self.colors

            // Code fences — highlight first so contents are skipped
            var codeRanges: [NSRange] = []
            for match in Self.codeFenceRegex.matches(in: text, range: fullRange) {
                codeRanges.append(match.range)
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.code, forCharacterRange: match.range)
            }

            func isInCodeBlock(_ range: NSRange) -> Bool {
                codeRanges.contains { NSIntersectionRange($0, range).length > 0 }
            }

            // Headings
            for match in Self.headingRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                let level = nsText.substring(with: match.range(at: 1)).count
                // Scale headings off the base size; preserves the original
                // 18.5→13 ramp when the base is the default 13pt.
                let size: CGFloat = max(parent.fontSize, parent.fontSize + 7 - CGFloat(level) * 1.5)
                let headingFont = NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
                layoutManager.addTemporaryAttribute(.font, value: headingFont, forCharacterRange: match.range)
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.heading, forCharacterRange: match.range)
            }

            // Bold
            for match in Self.boldRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                let boldFont = NSFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .bold)
                layoutManager.addTemporaryAttribute(.font, value: boldFont, forCharacterRange: match.range)
            }

            // Italic
            for match in Self.italicRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                let italicFont = NSFontManager.shared.convert(baseFont, toHaveTrait: .italicFontMask)
                layoutManager.addTemporaryAttribute(.font, value: italicFont, forCharacterRange: match.range)
            }

            // Inline code
            for match in Self.inlineCodeRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.code, forCharacterRange: match.range)
            }

            // Links [text](url)
            for match in Self.linkRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.link, forCharacterRange: match.range)
            }

            // List markers
            for match in Self.listMarkerRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.listMarker, forCharacterRange: match.range(at: 2))
            }

            // Blockquotes
            for match in Self.blockquoteRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.comment, forCharacterRange: match.range)
            }

            // Horizontal rules
            for match in Self.horizontalRuleRegex.matches(in: text, range: fullRange) {
                guard !isInCodeBlock(match.range) else { continue }
                layoutManager.addTemporaryAttribute(.foregroundColor, value: colors.comment, forCharacterRange: match.range)
            }
        }
    }
}

// MARK: - Editor Colors (light/dark only)

struct EditorSyntaxColors {
    let background: NSColor
    let text: NSColor
    let caret: NSColor
    let heading: NSColor
    let code: NSColor
    let codeBg: NSColor
    let link: NSColor
    let listMarker: NSColor
    let comment: NSColor

    init(isDark: Bool) {
        if isDark {
            background = NSColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1)
            text = NSColor(red: 0.85, green: 0.85, blue: 0.88, alpha: 1)
            caret = .white
            heading = NSColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 1)    // blue
            code = NSColor(red: 0.75, green: 0.85, blue: 0.65, alpha: 1)      // green
            codeBg = NSColor(white: 1.0, alpha: 0.05)
            link = NSColor(red: 0.45, green: 0.70, blue: 1.0, alpha: 1)       // bright blue
            listMarker = NSColor(red: 0.85, green: 0.65, blue: 0.45, alpha: 1) // orange
            comment = NSColor(red: 0.50, green: 0.55, blue: 0.60, alpha: 1)   // gray
        } else {
            background = .white
            text = NSColor(red: 0.15, green: 0.15, blue: 0.17, alpha: 1)
            caret = .black
            heading = NSColor(red: 0.0, green: 0.30, blue: 0.65, alpha: 1)    // dark blue
            code = NSColor(red: 0.15, green: 0.45, blue: 0.15, alpha: 1)      // dark green
            codeBg = NSColor(white: 0.0, alpha: 0.04)
            link = NSColor(red: 0.0, green: 0.35, blue: 0.75, alpha: 1)       // blue
            listMarker = NSColor(red: 0.65, green: 0.35, blue: 0.0, alpha: 1) // brown
            comment = NSColor(red: 0.45, green: 0.48, blue: 0.52, alpha: 1)   // gray
        }
    }
}

// MARK: - NSColor hex helper

extension NSColor {
    convenience init?(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}
