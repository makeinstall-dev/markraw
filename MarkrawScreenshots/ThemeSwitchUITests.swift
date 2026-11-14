// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import AppKit

/// Switching the app theme while windows are open: the Settings window and
/// the editor follow it. Not docs screenshots: `make screenshots` skips this
/// class; run it with `make ui-test TESTS=ThemeSwitchUITests`, which keeps the
/// attachments in build/screenshots/attachments.
///
/// Same isolation as `ScreenshotTests`: Screenshots configuration only,
/// `MARKRAW_UI_TEST=1`.
final class ThemeSwitchUITests: XCTestCase {

    private static let settingsID = "com_apple_SwiftUI_Settings_window"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let id = Bundle(for: ThemeSwitchUITests.self).bundleIdentifier
        guard id == ScreenshotTests.expectedBundleIdentifier else {
            throw ScreenshotTests.WrongConfiguration(bundleIdentifier: id)
        }
    }

    override func tearDown() {
        app?.terminate()
        app = nil
    }

    // MARK: - Tests

    /// Light → Dark → Auto in Settings. Every theme card's background follows
    /// the theme (the unselected cards used to keep the previous one).
    func testSettingsFollowsThemeSwitch() {
        launch(sample: nil, appTheme: "light", viewMode: "preview")
        let settings = openSettings()

        attach("theme-settings-1-light", settings)
        XCTAssertGreaterThan(luminance(of: card("dark", settings), in: settings), 0.6,
                             "unselected Dark card should be light under the Light theme")

        card("dark", settings).click()
        settle()
        attach("theme-settings-2-dark", settings)
        XCTAssertLessThan(luminance(of: card("light", settings), in: settings), 0.4,
                          "unselected Light card should be dark under the Dark theme")
        XCTAssertLessThan(luminance(of: card("auto", settings), in: settings), 0.4,
                          "unselected Auto card should be dark under the Dark theme")

        card("auto", settings).click()
        settle()
        attach("theme-settings-3-auto", settings)
        // Under Auto the cards follow the system, which the test doesn't set:
        // the unselected cards must agree with each other.
        let light = luminance(of: card("light", settings), in: settings)
        let dark = luminance(of: card("dark", settings), in: settings)
        XCTAssertEqual(light, dark, accuracy: 0.1, "unselected cards disagree under Auto")

        // The Appearance tab stays selected through the rebuilds.
        XCTAssertTrue(card("light", settings).exists, "Settings left the Appearance tab")
    }

    /// Edit mode, Light → Dark → Light from Settings: the editor's body text
    /// follows (it used to keep the previous theme's color). Checked on the
    /// screenshots; the body color isn't exposed to accessibility.
    func testEditorFollowsThemeSwitch() {
        launch(sample: "basics.md", appTheme: "light", viewMode: "edit")
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 10), "no editor")
        attach("theme-editor-1-light", mainWindow)

        for (step, theme) in [(2, "dark"), (3, "light")] {
            let settings = openSettings()
            card(theme, settings).click()
            settle()
            settings.typeKey("w", modifierFlags: .command)
            XCTAssertTrue(settings.waitForNonExistence(timeout: 5), "⌘W didn't close Settings")
            settle()
            XCTAssertTrue(app.textViews.firstMatch.exists, "the editor (the document's tab) is gone")
            attach("theme-editor-\(step)-\(theme)", mainWindow)
        }
    }

    // MARK: - Helpers

    /// An App Theme card in Settings (`app-theme-<auto|light|dark>`).
    private func card(_ theme: String, _ settings: XCUIElement) -> XCUIElement {
        settings.descendants(matching: .any)["app-theme-\(theme)"].firstMatch
    }

    private var mainWindow: XCUIElement {
        app.windows.matching(NSPredicate(format: "identifier != %@", Self.settingsID)).firstMatch
    }

    private func launch(sample: String?, appTheme: String, viewMode: String) {
        let app = XCUIApplication()
        app.launchEnvironment["MARKRAW_UI_TEST"] = "1"
        var arguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-MarkrawSceneWindowSize", "1280x800",
            "-MarkrawSceneAppTheme", appTheme,
            "-MarkrawSceneMarkdownTheme", "auto",
            "-MarkrawSceneTOC", "NO",
            "-MarkrawSceneSidebarPanel", "explorer",
            "-MarkrawSceneViewMode", viewMode,
        ]
        if let sample {
            arguments += [
                "-MarkrawSceneFolder", ScreenshotTests.samples.path,
                "-MarkrawSceneFile", ScreenshotTests.samples.appendingPathComponent(sample).path,
            ]
        }
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10), "no window")
        self.app = app
    }

    private func openSettings() -> XCUIElement {
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows[Self.settingsID]
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "no Settings window")
        let tab = settings.toolbars.buttons["Appearance"]
        if tab.exists { tab.click() }
        XCTAssertTrue(card("dark", settings).waitForExistence(timeout: 5), "no Dark theme card")
        return settings
    }

    /// Mean luminance (0 black … 1 white) of `element`'s area in a fresh
    /// screenshot of `window`.
    private func luminance(of element: XCUIElement, in window: XCUIElement) -> Double {
        XCTAssertTrue(element.exists, "no \(element)")
        let image = window.screenshot().image
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            XCTFail("no screenshot bitmap"); return -1
        }
        let windowFrame = window.frame
        let scale = CGFloat(cg.width) / windowFrame.width
        let frame = element.frame.offsetBy(dx: -windowFrame.minX, dy: -windowFrame.minY)
        // A few points in, off the card's border.
        let rect = CGRect(x: frame.minX * scale, y: frame.minY * scale,
                          width: frame.width * scale, height: frame.height * scale)
            .insetBy(dx: 4 * scale, dy: 4 * scale).integral
        guard let crop = cg.cropping(to: rect) else { XCTFail("card outside the screenshot"); return -1 }
        let bitmap = NSBitmapImageRep(cgImage: crop)
        var total = 0.0
        var count = 0
        for y in stride(from: 0, to: bitmap.pixelsHigh, by: 2) {
            for x in stride(from: 0, to: bitmap.pixelsWide, by: 2) {
                guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                total += 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
                count += 1
            }
        }
        return count > 0 ? total / Double(count) : -1
    }

    private func attach(_ name: String, _ window: XCUIElement) {
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func settle(seconds: TimeInterval = 1.5) {
        let pause = expectation(description: "settle")
        pause.isInverted = true
        wait(for: [pause], timeout: seconds)
    }
}
