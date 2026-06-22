// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class SlugTests: XCTestCase {

    // MARK: - Simple text

    func testSimpleText() {
        XCTAssertEqual(TOCItem.slugify("Hello World"), "hello-world")
    }

    func testSingleWord() {
        XCTAssertEqual(TOCItem.slugify("Introduction"), "introduction")
    }

    // MARK: - Special characters

    func testSpecialCharactersAreRemoved() {
        XCTAssertEqual(TOCItem.slugify("Hello, World! (2024)"), "hello-world-2024")
    }

    func testDotsAndColons() {
        XCTAssertEqual(TOCItem.slugify("v1.0: Release Notes"), "v10-release-notes")
    }

    func testBracketsAndParens() {
        XCTAssertEqual(TOCItem.slugify("Array [Int] (Swift)"), "array-int-swift")
    }

    // MARK: - Multiple spaces

    func testMultipleSpaces() {
        XCTAssertEqual(TOCItem.slugify("Hello   World"), "hello-world")
    }

    func testLeadingAndTrailingSpaces() {
        XCTAssertEqual(TOCItem.slugify("  Hello  "), "hello")
    }

    // MARK: - Dashes

    func testExistingDashesArePreserved() {
        XCTAssertEqual(TOCItem.slugify("well-known-text"), "well-known-text")
    }

    func testMultipleDashesCollapsed() {
        XCTAssertEqual(TOCItem.slugify("a -- b"), "a-b")
    }

    // MARK: - Unicode

    func testUnicodeLetters() {
        // \w in Swift regex matches Unicode word characters
        let result = TOCItem.slugify("Cafe")
        XCTAssertEqual(result, "cafe")
    }

    func testAccentedCharacters() {
        let result = TOCItem.slugify("Resume")
        XCTAssertEqual(result, "resume")
    }

    // MARK: - Edge cases

    func testEmptyString() {
        XCTAssertEqual(TOCItem.slugify(""), "")
    }

    func testOnlySpecialCharacters() {
        XCTAssertEqual(TOCItem.slugify("!@#$%"), "")
    }

    func testUnderscoresPreserved() {
        // \w matches word chars including underscore
        XCTAssertEqual(TOCItem.slugify("my_variable"), "my_variable")
    }
}
