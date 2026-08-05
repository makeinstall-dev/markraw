// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class ThemeColorsTests: XCTestCase {

    func testHexInitParsesComponents() throws {
        let color = try XCTUnwrap(NSColor(hex: "#0d1117"))
        XCTAssertEqual(color.redComponent, 13.0 / 255.0, accuracy: 0.001)
        XCTAssertEqual(color.greenComponent, 17.0 / 255.0, accuracy: 0.001)
        XCTAssertEqual(color.blueComponent, 23.0 / 255.0, accuracy: 0.001)
        XCTAssertEqual(color.alphaComponent, 1.0)
    }

    func testHexInitAcceptsMissingHash() throws {
        let color = try XCTUnwrap(NSColor(hex: "ffffff"))
        XCTAssertEqual(color.redComponent, 1.0, accuracy: 0.001)
        XCTAssertEqual(color.greenComponent, 1.0, accuracy: 0.001)
        XCTAssertEqual(color.blueComponent, 1.0, accuracy: 0.001)
    }

    func testNSBackgroundMatchesThemeHex() {
        // github-dark background is #0d1117 — the underPageBackgroundColor
        // must resolve to the same components so there's no flash mismatch.
        let dark = MarkdownTheme.githubDark.colors
        XCTAssertEqual(dark.background, "#0d1117")
        XCTAssertEqual(dark.nsBackground.redComponent, 13.0 / 255.0, accuracy: 0.001)

        let light = MarkdownTheme.githubLight.colors
        XCTAssertEqual(light.nsBackground.redComponent, 1.0, accuracy: 0.001)
    }
}
