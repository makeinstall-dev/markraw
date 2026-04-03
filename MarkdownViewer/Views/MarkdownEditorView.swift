import SwiftUI
import AppKit
import Combine

// MARK: - Markdown Editor View

struct MarkdownEditorView: NSViewRepresentable {
    @Binding var text: String
    let themeColors: ThemeColors
    var searchQuery: String = ""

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
        textView.usesFindBar = true

        // Monospaced font
        let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.font = font
        textView.typingAttributes = [
            .font: font,
            .foregroundColor: NSColor.textColor
        ]

        // Line wrapping
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        // Padding / margins
        textView.textContainerInset = NSSize(width: 16, height: 16)

        // Delegate
        textView.delegate = context.coordinator
        context.coordinator.textView = textView

        scrollView.documentView = textView

        // Apply initial text + theme
        applyTheme(to: textView)
        applyText(to: textView, context: context)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.parent = self

        applyTheme(to: textView)

        // Only update text if it changed externally (not from user typing)
        if !context.coordinator.isUpdatingFromTextView && textView.string != text {
            applyText(to: textView, context: context)
        }

        // Apply search highlighting
        context.coordinator.applySearchHighlighting(query: searchQuery)
    }

    // MARK: - Helpers

    private func applyTheme(to textView: NSTextView) {
        let bgColor = NSColor(hex: themeColors.background)
        let fgColor = NSColor(hex: themeColors.foreground)
        textView.backgroundColor = bgColor
        textView.textColor = fgColor
        textView.insertionPointColor = themeColors.isDark ? .white : .black
        textView.enclosingScrollView?.backgroundColor = bgColor

        // Update typing attributes so new text uses the theme foreground color
        let font = textView.font ?? NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.typingAttributes = [
            .font: font,
            .foregroundColor: fgColor
        ]
    }

    private func applyText(to textView: NSTextView, context: Context) {
        let coordinator = context.coordinator
        let selectedRange = textView.selectedRange()

        coordinator.isApplyingExternalUpdate = true
        textView.string = text
        coordinator.applySyntaxHighlighting()
        coordinator.isApplyingExternalUpdate = false

        // Restore cursor position (clamped to valid range)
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

        private var debounceTimer: Timer?
        private var highlightDebounceTimer: Timer?
        private var highlighter: SyntaxHighlighter?
        private var lastThemeKey: String = ""

        init(parent: MarkdownEditorView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isApplyingExternalUpdate else { return }
            guard let textView = notification.object as? NSTextView else { return }

            // Reset typing attributes to base font immediately so new keystrokes
            // don't inherit heading/bold/italic styles from the cursor position
            let baseFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
            let baseFg = NSColor(hex: parent.themeColors.foreground) ?? .textColor
            textView.typingAttributes = [.font: baseFont, .foregroundColor: baseFg]

            // Debounce binding update (~300ms)
            debounceTimer?.invalidate()
            debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { [weak self] _ in
                guard let self else { return }
                self.isUpdatingFromTextView = true
                self.parent.text = textView.string
                self.isUpdatingFromTextView = false
            }

            // Debounce syntax highlighting (~200ms)
            highlightDebounceTimer?.invalidate()
            highlightDebounceTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: false) { [weak self] _ in
                self?.applySyntaxHighlighting()
            }
        }

        private var lastSearchQuery: String = ""

        func applySearchHighlighting(query: String) {
            guard let textView, let layoutManager = textView.layoutManager else { return }

            let fullRange = NSRange(location: 0, length: (textView.string as NSString).length)

            // Remove previous search highlights
            layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)
            layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)

            lastSearchQuery = query

            let trimmed = query.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return }

            let text = textView.string as NSString
            let highlightBg = NSColor.systemYellow.withAlphaComponent(0.4)
            let highlightFg = parent.themeColors.isDark ? NSColor.black : NSColor.black
            var searchRange = NSRange(location: 0, length: text.length)
            var firstMatch: NSRange?

            while searchRange.location < text.length {
                let foundRange = text.range(of: trimmed, options: .caseInsensitive, range: searchRange)
                guard foundRange.location != NSNotFound else { break }

                layoutManager.addTemporaryAttribute(.backgroundColor, value: highlightBg, forCharacterRange: foundRange)
                layoutManager.addTemporaryAttribute(.foregroundColor, value: highlightFg, forCharacterRange: foundRange)

                if firstMatch == nil {
                    firstMatch = foundRange
                }

                searchRange.location = foundRange.location + foundRange.length
                searchRange.length = text.length - searchRange.location
            }

            // Scroll to first match
            if let match = firstMatch {
                textView.scrollRangeToVisible(match)
            }
        }

        func applySyntaxHighlighting() {
            guard let textView else { return }
            let themeKey = parent.themeColors.colorMode + parent.themeColors.background

            // Rebuild highlighter if theme changed
            if highlighter == nil || lastThemeKey != themeKey {
                highlighter = SyntaxHighlighter(themeColors: parent.themeColors)
                lastThemeKey = themeKey
            }

            guard let highlighter else { return }

            let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
            let highlighted = highlighter.highlight(textView.string, font: font)

            // Preserve selection
            let selectedRange = textView.selectedRange()

            // Apply to text storage
            textView.textStorage?.beginEditing()
            textView.textStorage?.setAttributedString(highlighted)
            textView.textStorage?.endEditing()

            // Restore cursor position
            let maxLocation = (textView.string as NSString).length
            let clampedLocation = min(selectedRange.location, maxLocation)
            let clampedLength = min(selectedRange.length, maxLocation - clampedLocation)
            textView.setSelectedRange(NSRange(location: clampedLocation, length: clampedLength))
        }
    }
}

// MARK: - NSColor Hex Helper

extension NSColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        self.init(calibratedRed: r, green: g, blue: b, alpha: 1.0)
    }
}
