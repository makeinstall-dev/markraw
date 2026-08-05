// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class JSEscapeTests: XCTestCase {

    // MARK: - Template literal variant

    func testTemplateLiteralEscapesBacktick() {
        XCTAssertEqual(JSEscape.templateLiteral("a`b"), "a\\`b")
    }

    func testTemplateLiteralEscapesDollar() {
        XCTAssertEqual(JSEscape.templateLiteral("${alert(1)}"), "\\${alert(1)}")
    }

    func testTemplateLiteralEscapesBackslashFirst() {
        // A literal backslash-backtick must become escaped-backslash,
        // escaped-backtick — not a double-escaped sequence.
        XCTAssertEqual(JSEscape.templateLiteral("\\`"), "\\\\\\`")
    }

    func testTemplateLiteralNeutralizesScriptClose() {
        let out = JSEscape.templateLiteral("x</script><script>alert(1)</script>")
        XCTAssertFalse(out.contains("</script"))
        XCTAssertTrue(out.contains("<\\/script"))
    }

    func testTemplateLiteralEscapesLineSeparators() {
        XCTAssertEqual(JSEscape.templateLiteral("a\u{2028}b\u{2029}c"), "a\\u2028b\\u2029c")
    }

    func testTemplateLiteralLeavesNewlinesAlone() {
        // Raw newlines are legal inside template literals.
        XCTAssertEqual(JSEscape.templateLiteral("line1\nline2"), "line1\nline2")
    }

    func testTemplateLiteralMaliciousDirectoryPathIsInert() {
        // Every backtick and dollar must end up backslash-escaped, so the
        // path can neither close the literal nor interpolate.
        let path = "/tmp/doc`+alert(1)+`s/${evil}"
        XCTAssertEqual(JSEscape.templateLiteral(path), "/tmp/doc\\`+alert(1)+\\`s/\\${evil}")
    }

    // MARK: - Single-quoted variant

    func testSingleQuotedEscapesQuote() {
        XCTAssertEqual(JSEscape.singleQuoted("it's"), "it\\'s")
    }

    func testSingleQuotedEscapesBackslashFirst() {
        XCTAssertEqual(JSEscape.singleQuoted("\\'"), "\\\\\\'")
    }

    func testSingleQuotedEscapesNewlines() {
        XCTAssertEqual(JSEscape.singleQuoted("a\nb\rc"), "a\\nb\\rc")
    }

    func testSingleQuotedEscapesLineSeparators() {
        XCTAssertEqual(JSEscape.singleQuoted("a\u{2028}b"), "a\\u2028b")
    }

    func testSingleQuotedQueryWithQuoteAndNewlineStaysOneLine() {
        let out = JSEscape.singleQuoted("don't\nbreak")
        XCTAssertFalse(out.contains("\n"))
        XCTAssertEqual(out, "don\\'t\\nbreak")
    }
}
