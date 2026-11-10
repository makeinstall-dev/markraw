// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class TOCItemTests: XCTestCase {

    // MARK: - Normal headings

    func testNormalHeadings() {
        let md = """
        # Title
        ## Subtitle
        ### Section
        """
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items[0].text, "Title")
        XCTAssertEqual(items[0].level, 1)
        XCTAssertEqual(items[1].text, "Subtitle")
        XCTAssertEqual(items[1].level, 2)
        XCTAssertEqual(items[2].text, "Section")
        XCTAssertEqual(items[2].level, 3)
    }

    // MARK: - All levels h1-h6

    func testAllHeadingLevels() {
        let md = """
        # H1
        ## H2
        ### H3
        #### H4
        ##### H5
        ###### H6
        """
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 6)
        for i in 0..<6 {
            XCTAssertEqual(items[i].level, i + 1)
        }
    }

    // MARK: - Headings inside code fences should be skipped

    func testHeadingsInsideCodeFencesAreSkipped() {
        let md = """
        # Real Heading
        ```
        # Not a heading
        ## Also not a heading
        ```
        ## Another Real Heading
        """
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].text, "Real Heading")
        XCTAssertEqual(items[1].text, "Another Real Heading")
    }

    func testHeadingsInsideTildeFencesAreSkipped() {
        let md = """
        # Before
        ~~~
        # Inside fence
        ~~~
        # After
        """
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].text, "Before")
        XCTAssertEqual(items[1].text, "After")
    }

    // MARK: - Empty input

    // MARK: - Display math

    func testHeadingsInsideDisplayMathAreSkipped() {
        let md = """
        # Before
        $$
        # not a heading
        x^2
        $$
        $$ y $$
        ## After
        """
        XCTAssertEqual(TOCItem.extract(from: md).map(\.text), ["Before", "After"])
    }

    // An unclosed $$, or one cut off by a blank line, isn't a math block
    // (same as the renderer), so it can't hide the headings that follow.
    func testUnclosedDisplayMathHidesNothing() {
        XCTAssertEqual(TOCItem.extract(from: "$$\n# One\n\n# Two\n$$").map(\.text), ["One", "Two"])
        XCTAssertEqual(TOCItem.extract(from: "$$ a\n# One").map(\.text), ["One"])
        XCTAssertEqual(TOCItem.extract(from: "$$\n$$\n# One").map(\.text), ["One"])
    }

    // A lone `$` inside $$…$$ breaks the block, as in the renderer.
    func testLoneDollarBreaksDisplayMath() {
        XCTAssertNil(TOCItem.mathBlockEnd(startingAt: 0, in: ["$$ a $ b $$"]))
        XCTAssertNil(TOCItem.mathBlockEnd(startingAt: 0, in: ["$$", "a $ b", "$$"]))
        XCTAssertEqual(TOCItem.mathBlockEnd(startingAt: 0, in: ["$$", "a \\$ b", "$$"]), 2)
    }

    // Math inside a fence is just code; the fence still wins.
    func testDollarsInsideCodeFenceDoNotOpenMath() {
        XCTAssertEqual(TOCItem.extract(from: "```\n$$\n```\n# One\n$$x$$").map(\.text), ["One"])
    }

    func testEmptyInput() {
        let items = TOCItem.extract(from: "")
        XCTAssertTrue(items.isEmpty)
    }

    func testNoHeadings() {
        let md = "Just some regular text\nwith no headings."
        let items = TOCItem.extract(from: md)
        XCTAssertTrue(items.isEmpty)
    }

    // MARK: - Headings with special characters

    func testHeadingsWithSpecialCharacters() {
        let md = "# Hello, World! (2024)"
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].text, "Hello, World! (2024)")
        // Slug should strip special chars
        XCTAssertEqual(items[0].slug, "hello-world-2024")
    }

    // MARK: - Headings with inline code

    func testHeadingsWithInlineCode() {
        let md = "## Using `let` and `var`"
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].text, "Using `let` and `var`")
        // Slug strips the backticks so it matches the rendered heading's id
        XCTAssertEqual(items[0].slug, "using-let-and-var")
    }

    // MARK: - Edge cases

    func testHashWithoutSpaceIsNotAHeading() {
        let md = "#NoSpace"
        let items = TOCItem.extract(from: md)
        XCTAssertTrue(items.isEmpty)
    }

    func testMoreThanSixHashes() {
        let md = "####### Not a heading"
        let items = TOCItem.extract(from: md)
        XCTAssertTrue(items.isEmpty)
    }

    func testShebangIsNotAHeading() {
        let md = "#! /bin/bash"
        let items = TOCItem.extract(from: md)
        XCTAssertTrue(items.isEmpty)
    }

    // MARK: - Headings with inline markup (slug must match the rendered id)

    func testHeadingWithLinkSlugStripsUrl() {
        let md = "## [Link to Google](https://google.com)"
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].slug, "link-to-google")
    }

    func testHeadingWithImageSlugUsesAltText() {
        let md = "## ![logo](img.png)"
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].slug, "logo")
    }

    func testHeadingWithBoldAndItalicSlugStripsMarkers() {
        let md = "## Heading with **bold** and *italic*"
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].slug, "heading-with-bold-and-italic")
    }

    func testHeadingWithBoldLinkSlugStripsMarkupAndUrl() {
        let md = "## [**bold link**](https://example.com)"
        let items = TOCItem.extract(from: md)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].slug, "bold-link")
    }
}
