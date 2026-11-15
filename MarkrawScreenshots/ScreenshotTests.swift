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
    // Names are `<scene>-<light|dark>`; scripts/screenshots.sh lists them.

    func testWelcomeLight() { welcome(.light) }
    func testWelcomeDark() { welcome(.dark) }

    func testPreviewBasicsLight() { preview("basics.md", .light, shot: "preview-basics-light") }
    func testPreviewBasicsDark() { preview("basics.md", .dark, shot: "preview-basics-dark") }

    func testEditLight() { edit(.light) }
    func testEditDark() { edit(.dark) }

    func testSplitLight() { split(.light) }
    func testSplitDark() { split(.dark) }

    func testTOCLight() { toc(.light) }
    func testTOCDark() { toc(.dark) }

    func testSampleCodeLight() { sample("code", .light) }
    func testSampleCodeDark() { sample("code", .dark) }
    func testSampleTablesLight() { sample("tables", .light) }
    func testSampleTablesDark() { sample("tables", .dark) }
    func testSampleImagesLight() { sample("images", .light) }
    func testSampleImagesDark() { sample("images", .dark) }
    func testSampleDiagramsLight() { sample("diagrams", .light) }
    func testSampleDiagramsDark() { sample("diagrams", .dark) }
    func testSampleMathLight() { sample("math", .light) }
    func testSampleMathDark() { sample("math", .dark) }
    func testSampleAlertsLight() { sample("alerts", .light) }
    func testSampleAlertsDark() { sample("alerts", .dark) }
    func testSampleFrontMatterLight() { sample("front-matter", .light) }
    func testSampleFrontMatterDark() { sample("front-matter", .dark) }
    func testSamplePageBreaksLight() { sample("page-breaks", .light) }
    func testSamplePageBreaksDark() { sample("page-breaks", .dark) }

    func testSettingsAppearanceLight() {
        launch(sample: nil, theme: .light)
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows["com_apple_SwiftUI_Settings_window"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "no Settings window")
        // Appearance is the first tab; select it in case another was remembered.
        let tab = settings.toolbars.buttons["Appearance"]
        if tab.exists { tab.click() }
        snapshot("settings-appearance-light", window: settings)
    }

    // MARK: - Scenes

    private func welcome(_ theme: Theme) {
        launch(sample: nil, theme: theme)
        snapshot("welcome-\(theme.appTheme)")
    }

    private func preview(_ sample: String, _ theme: Theme, shot: String) {
        launch(sample: sample, theme: theme)
        waitForRender()
        snapshot(shot)
    }

    /// `samples/<name>.md` in the preview, as `sample-<name>-<theme>`.
    private func sample(_ name: String, _ theme: Theme) {
        preview("\(name).md", theme, shot: "sample-\(name)-\(theme.appTheme)")
    }

    private func toc(_ theme: Theme) {
        launch(sample: "long-document.md", theme: theme, showTOC: true)
        waitForRender()
        snapshot("toc-\(theme.appTheme)")
    }

    private func edit(_ theme: Theme) {
        launch(sample: "basics.md", theme: theme, viewMode: "edit")
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 10), "no editor")
        snapshot("edit-\(theme.appTheme)")
    }

    private func split(_ theme: Theme) {
        launch(sample: "basics.md", theme: theme, viewMode: "split")
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 10), "no editor")
        waitForRender()
        snapshot("split-\(theme.appTheme)")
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
    private func snapshot(_ name: String, window: XCUIElement? = nil) {
        // Let overlay scrollbars (shown when a scroll view appears) fade out,
        // and the app drop the launch focus (see UITestScene.attach).
        settle(seconds: 2)
        let attachment = XCTAttachment(screenshot: (window ?? app.windows.firstMatch).screenshot())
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
