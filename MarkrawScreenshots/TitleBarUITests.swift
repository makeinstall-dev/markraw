// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import AppKit

/// The main window's title bar keeps its background and the line under it
/// when the window is resized. On macOS 26 the system's title bar background
/// goes away on some resizes, and the sidebar's color then showed through
/// (see `TitleBarBackground`). Not docs screenshots: run it with
/// `make ui-test TESTS=TitleBarUITests`.
///
/// Same isolation as `ScreenshotTests`: Screenshots configuration only,
/// `MARKRAW_UI_TEST=1`.
final class TitleBarUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let id = Bundle(for: TitleBarUITests.self).bundleIdentifier
        guard id == ScreenshotTests.expectedBundleIdentifier else {
            throw ScreenshotTests.WrongConfiguration(bundleIdentifier: id)
        }
    }

    override func tearDown() {
        app?.terminate()
        app = nil
    }

    func testTitleBarSurvivesResizeInLightTheme() { checkTitleBarAcrossResizes(appTheme: "light") }

    func testTitleBarSurvivesResizeInDarkTheme() { checkTitleBarAcrossResizes(appTheme: "dark") }

    // MARK: - Helpers

    private func checkTitleBarAcrossResizes(appTheme: String) {
        launch(appTheme: appTheme)
        let window = app.windows.firstMatch
        assertTitleBar(window, "\(appTheme)-1-launch")

        // Drag the right edge in, the bottom edge up, then the right edge
        // back out by a little: three resizes of different sizes.
        let drags: [(edge: CGVector, by: CGVector)] = [
            (CGVector(dx: 1, dy: 0.5), CGVector(dx: -80, dy: 0)),
            (CGVector(dx: 0.5, dy: 1), CGVector(dx: 0, dy: -60)),
            (CGVector(dx: 1, dy: 0.5), CGVector(dx: 7, dy: 0)),
        ]
        for (index, drag) in drags.enumerated() {
            let before = window.frame.size
            let start = window.coordinate(withNormalizedOffset: drag.edge)
            start.press(forDuration: 0.3, thenDragTo: start.withOffset(drag.by))
            settle()
            XCTAssertNotEqual(window.frame.size, before, "drag \(index + 1) didn't resize the window")
            assertTitleBar(window, "\(appTheme)-\(index + 2)-resized")
        }
    }

    /// The title bar above the sidebar has the color of the rest of the title
    /// bar (the sidebar's own background is a different shade), and a line
    /// separates the title bar from the content, above the sidebar and above
    /// the tab bar.
    private func assertTitleBar(_ window: XCUIElement, _ name: String) {
        let screenshot = window.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "titlebar-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let cg = screenshot.image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            XCTFail("no screenshot bitmap"); return
        }
        let bitmap = NSBitmapImageRep(cgImage: cg)
        let scale = CGFloat(cg.width) / window.frame.width
        func luminance(x: CGFloat, y: CGFloat) -> Double {
            guard let c = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB) else {
                XCTFail("(\(x), \(y)) is outside the screenshot"); return -1
            }
            return 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
        }
        /// Whether a row between 40 and 60 points down (the title bar is 52
        /// points tall) stands out from the title bar's color at column `x`.
        func hasLine(x: CGFloat, against background: Double) -> Bool {
            stride(from: 40.0 * scale, through: 60.0 * scale, by: 1).contains { row in
                abs(luminance(x: x, y: row / scale) - background) > 0.03
            }
        }

        // Points from the window's top left. The sidebar spans 45 to 305; 250
        // is right of the window title. 480 is above the empty part of the
        // tab bar, left of the toolbar's buttons.
        let sidebarColumn: CGFloat = 250
        let detailColumn: CGFloat = 480
        let aboveDetail = luminance(x: detailColumn, y: 10)
        let aboveSidebar = luminance(x: sidebarColumn, y: 10)
        XCTAssertEqual(aboveSidebar, aboveDetail, accuracy: 0.01,
                       "\(name): the title bar above the sidebar has another color (the sidebar shows through)")
        XCTAssertTrue(hasLine(x: detailColumn, against: aboveDetail),
                      "\(name): no line under the title bar, above the tab bar")
        XCTAssertTrue(hasLine(x: sidebarColumn, against: aboveSidebar),
                      "\(name): no line under the title bar, above the sidebar")
    }

    private func launch(appTheme: String) {
        let app = XCUIApplication()
        app.launchEnvironment["MARKRAW_UI_TEST"] = "1"
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-MarkrawSceneWindowSize", "1100x700",
            "-MarkrawSceneAppTheme", appTheme,
            "-MarkrawSceneMarkdownTheme", "auto",
            "-MarkrawSceneTOC", "NO",
            "-MarkrawSceneSidebarPanel", "explorer",
            "-MarkrawSceneViewMode", "preview",
            "-MarkrawSceneFolder", ScreenshotTests.samples.path,
            "-MarkrawSceneFile", ScreenshotTests.samples.appendingPathComponent("basics.md").path,
        ]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10), "no window")
        self.app = app
        settle()
    }

    private func settle(seconds: TimeInterval = 1.5) {
        let pause = expectation(description: "settle")
        pause.isInverted = true
        wait(for: [pause], timeout: seconds)
    }
}
