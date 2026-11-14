// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import AppKit
import SwiftUI
@testable import Markraw

/// A theme change recolors text already in the editor, and the window theme
/// mapping that the main windows, Settings, Help and About share.
@MainActor
final class ThemeSwitchTests: XCTestCase {

    // MARK: Editor

    private let sample = "plain words\n\n# Heading\n\nmore `code` and [a link](https://example.com)\n"

    /// The editor as `makeNSView` sets it up: appearance first, then the text.
    private func editor(isDark: Bool) -> (MarkdownEditorView.Coordinator, NSTextView) {
        let c = MarkdownEditorView.Coordinator(parent: MarkdownEditorView(text: .constant(sample)))
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        tv.isRichText = false
        c.textView = tv
        c.applyAppearance(isDark: isDark)
        tv.string = sample
        c.applyBaseTextColor()
        c.applySyntaxHighlighting()
        return (c, tv)
    }

    private func storedColor(_ tv: NSTextView, at index: Int) -> NSColor? {
        tv.textStorage?.attribute(.foregroundColor, at: index, effectiveRange: nil) as? NSColor
    }

    private func highlightColor(_ tv: NSTextView, of substring: String) -> NSColor? {
        let location = (tv.string as NSString).range(of: substring).location
        return tv.layoutManager?.temporaryAttribute(.foregroundColor, atCharacterIndex: location,
                                                    effectiveRange: nil) as? NSColor
    }

    func testDarkToLightRecolorsPlainText() {
        let (c, tv) = editor(isDark: true)
        XCTAssertEqual(storedColor(tv, at: 0), EditorSyntaxColors(isDark: true).text)

        c.applyAppearance(isDark: false)
        let light = EditorSyntaxColors(isDark: false)
        XCTAssertEqual(storedColor(tv, at: 0), light.text, "plain text takes the light body color")
        XCTAssertEqual(tv.backgroundColor, light.background)
        XCTAssertEqual(tv.typingAttributes[.foregroundColor] as? NSColor, light.text)
        XCTAssertEqual(highlightColor(tv, of: "# Heading"), light.heading)
        XCTAssertEqual(highlightColor(tv, of: "`code`"), light.code)
        XCTAssertEqual(highlightColor(tv, of: "[a link]"), light.link)
    }

    func testLightToDarkRecolorsPlainText() {
        let (c, tv) = editor(isDark: false)
        c.applyAppearance(isDark: true)
        let dark = EditorSyntaxColors(isDark: true)
        XCTAssertEqual(storedColor(tv, at: 0), dark.text)
        XCTAssertEqual(highlightColor(tv, of: "`code`"), dark.code)
    }

    /// New text pushed in later (a tab switch, a reload, split-mode live
    /// updates) keeps the current theme's body color.
    func testTextLoadedAfterAThemeChangeUsesTheNewColor() {
        let (c, tv) = editor(isDark: true)
        c.applyAppearance(isDark: false)
        tv.string = "another document"
        c.applyBaseTextColor()
        XCTAssertEqual(storedColor(tv, at: 0), EditorSyntaxColors(isDark: false).text)
    }

    func testRecoloringRegistersNoUndo() {
        let (c, tv) = editor(isDark: true)
        tv.allowsUndo = true
        tv.undoManager?.removeAllActions()
        c.applyAppearance(isDark: false)
        XCTAssertFalse(tv.undoManager?.canUndo ?? false)
    }

    // MARK: Window theme

    func testAppearanceNames() {
        XCTAssertNil(AppTheme.auto.appearanceName)
        XCTAssertEqual(AppTheme.light.appearanceName, .aqua)
        XCTAssertEqual(AppTheme.dark.appearanceName, .darkAqua)
    }

    func testResolvedColorSchemeIsAlwaysExplicit() {
        XCTAssertEqual(AppTheme.auto.resolvedColorScheme(systemIsDark: true), .dark)
        XCTAssertEqual(AppTheme.auto.resolvedColorScheme(systemIsDark: false), .light)
        XCTAssertEqual(AppTheme.light.resolvedColorScheme(systemIsDark: true), .light)
        XCTAssertEqual(AppTheme.dark.resolvedColorScheme(systemIsDark: false), .dark)
    }

    /// Every theme switch rebuilds the content, including Light → Auto and
    /// Dark → Auto when the system already matches.
    func testContentIdentityChangesOnEveryThemeSwitch() {
        for systemIsDark in [false, true] {
            let ids = AppTheme.allCases.map { $0.contentIdentity(systemIsDark: systemIsDark) }
            XCTAssertEqual(Set(ids).count, ids.count)
        }
        XCTAssertNotEqual(AppTheme.auto.contentIdentity(systemIsDark: false),
                          AppTheme.auto.contentIdentity(systemIsDark: true),
                          "under Auto a system appearance change rebuilds too")
    }

    func testWindowAppearanceSetterAppliesEachTheme() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let coordinator = WindowAppearanceSetter.Coordinator()
        coordinator.apply(.dark, to: window, pinsTitlebarSeparator: false)
        XCTAssertEqual(window.appearance?.name, .darkAqua)
        coordinator.apply(.light, to: window, pinsTitlebarSeparator: false)
        XCTAssertEqual(window.appearance?.name, .aqua)
        coordinator.apply(.auto, to: window, pinsTitlebarSeparator: false)
        XCTAssertNil(window.appearance)
    }
}
