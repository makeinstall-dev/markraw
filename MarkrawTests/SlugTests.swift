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
        // GitHub slugger does not collapse: each space → one hyphen
        XCTAssertEqual(TOCItem.slugify("Hello   World"), "hello---world")
    }

    func testLeadingAndTrailingSpaces() {
        // Spaces → hyphens (no trimming — matches github-slugger)
        XCTAssertEqual(TOCItem.slugify("  Hello  "), "--hello--")
    }

    // MARK: - Dashes

    func testExistingDashesArePreserved() {
        XCTAssertEqual(TOCItem.slugify("well-known-text"), "well-known-text")
    }

    func testMultipleDashesNotCollapsed() {
        // GitHub slugger keeps consecutive dashes (so "a — b" → "a--b")
        XCTAssertEqual(TOCItem.slugify("a -- b"), "a----b")
    }

    // MARK: - Unicode

    func testUnicodeLetters() {
        let result = TOCItem.slugify("Cafe")
        XCTAssertEqual(result, "cafe")
    }

    func testAccentedCharactersKept() {
        // GitHub slugger keeps accented letters (does NOT strip to ASCII)
        XCTAssertEqual(TOCItem.slugify("Placa-mãe"), "placa-mãe")
        XCTAssertEqual(TOCItem.slugify("Memória"), "memória")
        XCTAssertEqual(TOCItem.slugify("Índice"), "índice")
        XCTAssertEqual(TOCItem.slugify("Acessórios"), "acessórios")
    }

    // MARK: - Edge cases

    func testEmptyString() {
        XCTAssertEqual(TOCItem.slugify(""), "")
    }

    func testOnlySpecialCharacters() {
        XCTAssertEqual(TOCItem.slugify("!@#$%"), "")
    }

    func testUnderscoresPreserved() {
        XCTAssertEqual(TOCItem.slugify("my_variable"), "my_variable")
    }

    // MARK: - Em-dashes (GitHub slugger treats them as separators, not collapsed)

    func testEmDashProducesDoubleHyphen() {
        XCTAssertEqual(TOCItem.slugify("Tabela mestra — por componente"),
                       "tabela-mestra--por-componente")
    }

    // MARK: - Markdown inline markup (slug must match the rendered heading id)

    func testSlugStripsInlineCodeBackticks() {
        XCTAssertEqual(TOCItem.slugify("Using `let` and `var`"), "using-let-and-var")
    }

    func testSlugStripsLinkUrlKeepsText() {
        XCTAssertEqual(TOCItem.slugify("[Link to Google](https://google.com)"), "link-to-google")
    }

    func testSlugStripsImageKeepsAltText() {
        XCTAssertEqual(TOCItem.slugify("![logo](img.png)"), "logo")
    }

    func testSlugStripsBoldAndItalicMarkers() {
        XCTAssertEqual(TOCItem.slugify("Heading with **bold** and *italic*"), "heading-with-bold-and-italic")
    }

    func testSlugStripsBoldLink() {
        XCTAssertEqual(TOCItem.slugify("[**bold link**](https://example.com)"), "bold-link")
    }
}
