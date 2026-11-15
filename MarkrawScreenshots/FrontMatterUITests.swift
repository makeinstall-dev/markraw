// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest

/// Showing and hiding front matter: View > Show Front Matter and the toggle in
/// Settings > Content both change the open preview, and agree with each
/// other. Not docs screenshots: run it with
/// `make ui-test TESTS=FrontMatterUITests`.
///
/// Same isolation as `ScreenshotTests`: Screenshots configuration only,
/// `MARKRAW_UI_TEST=1`.
final class FrontMatterUITests: XCTestCase {

    private static let settingsID = "com_apple_SwiftUI_Settings_window"
    /// A value from `samples/front-matter.md`'s front matter, shown only in
    /// its table.
    private static let frontMatterValue = "Ada Lovelace"
    private static let toggleLabel = "Show front matter above the document"
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let id = Bundle(for: FrontMatterUITests.self).bundleIdentifier
        guard id == ScreenshotTests.expectedBundleIdentifier else {
            throw ScreenshotTests.WrongConfiguration(bundleIdentifier: id)
        }
    }

    override func tearDown() {
        app?.terminate()
        app = nil
    }

    func testFrontMatterCanBeHiddenFromTheViewMenuAndSettings() {
        launch()
        XCTAssertTrue(frontMatterText.waitForExistence(timeout: 10), "front matter not shown at first")
        attach("front-matter-1-shown")

        // View > Show Front Matter hides it in the open preview.
        clickShowFrontMatter()
        XCTAssertTrue(frontMatterText.waitForNonExistence(timeout: 5), "View menu didn't hide the front matter")
        XCTAssertTrue(app.webViews.firstMatch.exists, "the preview is gone")
        attach("front-matter-2-hidden-from-menu")

        // Settings shows the toggle off, and turning it on shows the table again.
        let settings = openContentSettings()
        let toggle = settings.checkBoxes[Self.toggleLabel]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "no front matter toggle in Settings > Content")
        XCTAssertEqual(toggle.value as? Int, 0, "Settings toggle doesn't follow the View menu")
        toggle.click()
        XCTAssertTrue(frontMatterText.waitForExistence(timeout: 5), "Settings toggle didn't show the front matter")
        settings.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(settings.waitForNonExistence(timeout: 5), "⌘W didn't close Settings")
        attach("front-matter-3-shown-from-settings")

        // The menu item follows the Settings toggle: choosing it now hides again.
        clickShowFrontMatter()
        XCTAssertTrue(frontMatterText.waitForNonExistence(timeout: 5),
                      "View menu out of step with Settings: choosing it didn't hide the front matter")
    }

    // MARK: - Helpers

    private var frontMatterText: XCUIElement {
        app.webViews.staticTexts[Self.frontMatterValue]
    }

    private func clickShowFrontMatter() {
        app.menuBars.menuBarItems["View"].click()
        let item = app.menuBars.menuItems["Show Front Matter"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "no View > Show Front Matter")
        item.click()
    }

    private func openContentSettings() -> XCUIElement {
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows[Self.settingsID]
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "no Settings window")
        let tab = settings.toolbars.buttons["Content"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "no Content tab")
        tab.click()
        return settings
    }

    private func launch() {
        let app = XCUIApplication()
        app.launchEnvironment["MARKRAW_UI_TEST"] = "1"
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-MarkrawSceneWindowSize", "1280x800",
            "-MarkrawSceneAppTheme", "light",
            "-MarkrawSceneMarkdownTheme", "auto",
            "-MarkrawSceneTOC", "NO",
            "-MarkrawSceneSidebarPanel", "explorer",
            "-MarkrawSceneViewMode", "preview",
            "-MarkrawSceneFolder", ScreenshotTests.samples.path,
            "-MarkrawSceneFile", ScreenshotTests.samples.appendingPathComponent("front-matter.md").path,
        ]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10), "no window")
        self.app = app
    }

    private func attach(_ name: String) {
        let window = app.windows.matching(NSPredicate(format: "identifier != %@", Self.settingsID)).firstMatch
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
