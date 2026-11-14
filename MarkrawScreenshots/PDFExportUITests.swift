// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import PDFKit

/// File → Export as PDF… driven through the real save panel: the options it
/// shows, the PDF it writes, and that the panel follows the app theme. Run
/// them with `make ui-test` (never as part of `make test`); like the
/// screenshots, they only run in the `Screenshots` configuration, with
/// `MARKRAW_UI_TEST=1`.
///
/// Each test exports into a folder of its own in the temporary directory,
/// which `-MarkrawSceneSaveDirectory` makes the save panel's starting folder.
final class PDFExportUITests: XCTestCase {

    private var app: XCUIApplication!
    private var exportDirectory: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let id = Bundle(for: PDFExportUITests.self).bundleIdentifier
        guard id == ScreenshotTests.expectedBundleIdentifier else {
            throw ScreenshotTests.WrongConfiguration(bundleIdentifier: id)
        }
        exportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("markraw-uitest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        app?.terminate()
        app = nil
        if let exportDirectory { try? FileManager.default.removeItem(at: exportDirectory) }
    }

    // MARK: - Tests

    /// The panel's options, an export with them changed, and the next export
    /// starting from what was chosen.
    func testExportWithOptionsWritesPaginatedPDF() throws {
        launch(sample: "page-breaks.md", theme: .light)
        openExportPanel()

        // Defaults: the selected Markdown theme (GitHub Light), 12 pt, no numbers.
        XCTAssertEqual(theme.value as? String, "GitHub Light")
        XCTAssertEqual(textSize.value as? String, "12 pt")
        XCTAssertEqual(isOn(pageNumbers), false)
        XCTAssertTrue(app.staticTexts["PDF export uses light themes only."].exists, "no caption under Theme")

        // Only the light themes are offered.
        theme.click()
        let offered = theme.menuItems.allElementsBoundByIndex.map(\.title)
        XCTAssertEqual(offered, ["GitHub Light", "Solarized Light", "One Light", "Catppuccin Latte",
                                 "Gruvbox Light", "Everforest Light", "Ayu Light"])
        theme.menuItems["Solarized Light"].click()

        choose("US Letter", in: paperSize)
        choose("Wide", in: margins)
        choose("10 pt", in: textSize)
        pageNumbers.click()
        XCTAssertEqual(isOn(pageNumbers), true)
        attachPanel(named: "pdf-export-panel-light")

        let document = try save(expecting: "page-breaks.pdf")

        // samples/page-breaks.md has two page-break lines: three pages.
        XCTAssertEqual(document.pageCount, 3)
        for index in 0..<document.pageCount {
            let page = try XCTUnwrap(document.page(at: index))
            let box = page.bounds(for: .mediaBox)
            XCTAssertEqual(box.width, 612, accuracy: 1, "page \(index + 1) isn't US Letter")
            XCTAssertEqual(box.height, 792, accuracy: 1, "page \(index + 1) isn't US Letter")
            XCTAssertTrue(page.string?.contains("\(index + 1) / 3") == true, "page \(index + 1) has no page number")
        }
        XCTAssertTrue(document.page(at: 0)?.string?.contains("Starting a new page") == true)
        XCTAssertTrue(document.page(at: 1)?.string?.contains("What stays together") == true)
        XCTAssertTrue(document.page(at: 2)?.string?.contains("A third page") == true)

        // The next export starts from those choices.
        openExportPanel()
        XCTAssertEqual(theme.value as? String, "Solarized Light")
        XCTAssertEqual(paperSize.value as? String, "US Letter")
        XCTAssertEqual(margins.value as? String, "Wide")
        XCTAssertEqual(textSize.value as? String, "10 pt")
        XCTAssertEqual(isOn(pageNumbers), true)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(waitForDisappearance(of: theme), "Cancel didn't close the panel")
    }

    /// Cancelling writes nothing and keeps the previous choices.
    func testCancelWritesNothing() {
        launch(sample: "page-breaks.md", theme: .light)
        openExportPanel()
        choose("Wide", in: margins)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(waitForDisappearance(of: theme), "Cancel didn't close the panel")
        XCTAssertEqual(try? FileManager.default.contentsOfDirectory(atPath: exportDirectory.path), [])

        openExportPanel()
        XCTAssertEqual(margins.value as? String, "Normal")
        app.typeKey(.escape, modifierFlags: [])
    }

    /// With a dark app and a dark Markdown theme, the panel is dark (it
    /// follows the app theme, whatever the system's appearance), the theme
    /// starts on GitHub Light, and the PDF has a light page.
    func testDarkAppGetsDarkPanelAndLightPDF() throws {
        launch(sample: "page-breaks.md", theme: .dark)
        openExportPanel()
        XCTAssertEqual(theme.value as? String, "GitHub Light")
        theme.click()
        XCTAssertFalse(theme.menuItems.allElementsBoundByIndex.map(\.title).contains { $0.contains("Dark") })
        app.typeKey(.escape, modifierFlags: []) // closes the menu, not the panel
        XCTAssertTrue(theme.exists, "the panel closed with the menu")

        let panel = attachPanel(named: "pdf-export-panel-dark")
        XCTAssertLessThan(try brightness(of: panel), 0.45, "the save panel isn't dark in a dark app")

        let document = try save(expecting: "page-breaks.pdf")
        let page = try XCTUnwrap(document.page(at: 0))
        let image = page.thumbnail(of: CGSize(width: 300, height: 400), for: .mediaBox)
        XCTAssertGreaterThan(try brightness(of: image), 0.8, "the PDF page isn't light")
    }

    /// The same panel in a light app is light.
    func testLightAppGetsLightPanel() throws {
        launch(sample: "page-breaks.md", theme: .light)
        openExportPanel()
        let panel = attachPanel(named: "pdf-export-panel-light-app")
        XCTAssertGreaterThan(try brightness(of: panel), 0.55, "the save panel isn't light in a light app")
        app.typeKey(.escape, modifierFlags: [])
    }

    // MARK: - The panel's controls

    private var theme: XCUIElement { app.popUpButtons["pdf-export-theme"] }
    private var paperSize: XCUIElement { app.popUpButtons["pdf-export-paper-size"] }
    private var margins: XCUIElement { app.popUpButtons["pdf-export-margins"] }
    private var textSize: XCUIElement { app.popUpButtons["pdf-export-text-size"] }
    private var pageNumbers: XCUIElement { app.checkBoxes["pdf-export-page-numbers"] }

    private func isOn(_ checkbox: XCUIElement) -> Bool? {
        switch checkbox.value {
        case let number as NSNumber: return number.boolValue
        case let text as String: return text == "1"
        default: return nil
        }
    }

    private func choose(_ title: String, in popUp: XCUIElement) {
        popUp.click()
        let item = popUp.menuItems[title]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "no \(title) in \(popUp.identifier)")
        item.click()
        XCTAssertEqual(popUp.value as? String, title)
    }

    // MARK: - Helpers

    private func launch(sample: String, theme: ScreenshotTests.Theme) {
        let app = XCUIApplication()
        app.launchEnvironment["MARKRAW_UI_TEST"] = "1"
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-MarkrawSceneWindowSize", "1280x800",
            "-MarkrawSceneAppTheme", theme.appTheme,
            "-MarkrawSceneMarkdownTheme", theme.markdownTheme,
            "-MarkrawSceneSidebarPanel", "explorer",
            "-MarkrawSceneViewMode", "preview",
            "-MarkrawSceneFolder", ScreenshotTests.samples.path,
            "-MarkrawSceneFile", ScreenshotTests.samples.appendingPathComponent(sample).path,
            "-MarkrawSceneSaveDirectory", exportDirectory.path,
        ]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10), "no window")
        let state = app.descendants(matching: .any)["preview-render-state"]
        XCTAssertTrue(state.waitForExistence(timeout: 10), "no preview-render-state element")
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'done'"), object: state)
        XCTAssertEqual(XCTWaiter().wait(for: [done], timeout: 10), .completed, "preview didn't finish rendering")
        self.app = app
    }

    /// File → Export as PDF… (⌥⌘P), waiting for the panel's options.
    private func openExportPanel() {
        app.typeKey("p", modifierFlags: [.command, .option])
        XCTAssertTrue(theme.waitForExistence(timeout: 10), "the Export as PDF panel has no Theme pop-up")
    }

    /// Press Save and wait for the PDF (the panel suggests the document's
    /// name, in `exportDirectory`).
    private func save(expecting name: String) throws -> PDFDocument {
        app.typeKey(.return, modifierFlags: [])
        let url = exportDirectory.appendingPathComponent(name)
        let written = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in PDFDocument(url: url) != nil }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [written], timeout: 20), .completed, "no PDF at \(url.path)")
        XCTAssertTrue(waitForDisappearance(of: theme), "the panel stayed open after Save")
        return try XCTUnwrap(PDFDocument(url: url))
    }

    private func waitForDisappearance(of element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// The window holding the options (the save panel), whatever kind of
    /// element XCUITest reports it as.
    private var panel: XCUIElement {
        for query in [app.dialogs, app.sheets, app.windows] {
            let match = query.containing(.popUpButton, identifier: "pdf-export-theme").firstMatch
            if match.exists { return match }
        }
        return app.windows.firstMatch
    }

    /// Attach a screenshot of the save panel to the test's results, and
    /// return it.
    @discardableResult
    private func attachPanel(named name: String) -> NSImage {
        let screenshot = panel.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        return screenshot.image
    }

    /// Mean brightness of an image, 0 (black) to 1 (white).
    private func brightness(of image: NSImage) throws -> Double {
        let cgImage = try XCTUnwrap(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
        let width = 64, height = 64
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var total = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            total += 0.2126 * Double(pixels[index]) + 0.7152 * Double(pixels[index + 1]) + 0.0722 * Double(pixels[index + 2])
        }
        return total / Double(width * height) / 255
    }
}
