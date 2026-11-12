// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest

/// The screenshots in `docs/screenshots/`, one test per shot. Run them with
/// `make screenshots` (never as part of `make test`): it builds the
/// `Screenshots` configuration, whose bundle ids keep the run away from the
/// user's real Markraw, then exports the attachments into the docs.
///
/// Every launch sets `MARKRAW_UI_TEST=1` (throwaway preferences, no session)
/// and the scene arguments `LaunchMode.Scene` reads.
final class ScreenshotTests: XCTestCase {

    /// The repository root, from this file's path (no hard-coded home paths).
    static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    static let samples = repoRoot.appendingPathComponent("samples")

    enum Theme {
        case light, dark

        var appTheme: String { self == .light ? "light" : "dark" }
        var markdownTheme: String { self == .light ? "github-light" : "github-dark" }
    }

    private var app: XCUIApplication!

    /// Only the `Screenshots` configuration's ids are safe to run: in any
    /// other, the app under test is the user's real Markraw.
    static let expectedBundleIdentifier = "com.carlosroberto.markraw.screenshots.uitests"

    struct WrongConfiguration: Error, CustomStringConvertible {
        let bundleIdentifier: String?
        var description: String {
            "UI tests run only in the Screenshots configuration (make screenshots); "
                + "this test bundle is \(bundleIdentifier ?? "nil"), expected \(ScreenshotTests.expectedBundleIdentifier)"
        }
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
        let id = Bundle(for: ScreenshotTests.self).bundleIdentifier
        guard id == Self.expectedBundleIdentifier else { throw WrongConfiguration(bundleIdentifier: id) }
    }

    override func tearDown() {
        app?.terminate()
        app = nil
    }

    // MARK: - Shots

    func testPreviewBasicsLight() {
        launch(sample: "basics.md", theme: .light)
        waitForRender()
        snapshot("preview-basics-light")
    }

    // MARK: - Helpers

    /// Launch with `samples/` open in the sidebar and `sample` (if any) in
    /// a tab.
    private func launch(sample: String?, theme: Theme, viewMode: String = "preview",
                        showTOC: Bool = false) {
        let app = XCUIApplication()
        app.launchEnvironment["MARKRAW_UI_TEST"] = "1"
        var arguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-MarkrawSceneWindowSize", "1280x800",
            "-MarkrawSceneAppTheme", theme.appTheme,
            "-MarkrawSceneMarkdownTheme", theme.markdownTheme,
            "-MarkrawSceneTOC", showTOC ? "YES" : "NO",
            "-MarkrawSceneSidebarPanel", "explorer",
            "-MarkrawSceneViewMode", viewMode,
        ]
        if let sample {
            arguments += [
                "-MarkrawSceneFolder", Self.samples.path,
                "-MarkrawSceneFile", Self.samples.appendingPathComponent(sample).path,
            ]
        }
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10), "no window")
        self.app = app
    }

    /// Wait for the preview's `body[data-render-state="done"]`, relayed by
    /// the app as the `preview-render-state` accessibility element.
    private func waitForRender(timeout: TimeInterval = 10) {
        let element = app.descendants(matching: .any)["preview-render-state"]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "no preview-render-state element")
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'done'"),
                                             object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [done], timeout: timeout), .completed,
                       "preview didn't finish rendering (state: \(element.value ?? "nil"))")
    }

    /// Screenshot the front window as an attachment named `name`, which
    /// `scripts/screenshots.sh` copies to `docs/screenshots/<name>.png`.
    private func snapshot(_ name: String) {
        // Let overlay scrollbars (shown when a scroll view appears) fade out.
        settle(seconds: 1.5)
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func settle(seconds: TimeInterval) {
        let pause = expectation(description: "settle")
        pause.isInverted = true
        wait(for: [pause], timeout: seconds)
    }
}
