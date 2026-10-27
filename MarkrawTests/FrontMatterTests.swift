// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FrontMatterTests: XCTestCase {

    // MARK: - Splitting

    func testNoFrontMatterReturnsInputUnchanged() {
        let md = "# Title\n\n---\nnot: front matter\n---\n"
        let (fm, body) = FrontMatter.split(md)
        XCTAssertNil(fm)
        XCTAssertEqual(body, md)
    }

    func testUnclosedFrontMatterIsNotSplit() {
        let md = "---\ntitle: x\n# Heading"
        XCTAssertNil(FrontMatter.split(md).frontMatter)
    }

    func testSplitsBodyAfterClosingFence() {
        let (fm, body) = FrontMatter.split("---\ntitle: Hello\n---\n# Heading\ntext")
        XCTAssertEqual(fm?.entries, [.init(key: "title", value: .scalar("Hello"))])
        XCTAssertEqual(body, "# Heading\ntext")
    }

    func testDotsCloseTheBlock() {
        let (fm, body) = FrontMatter.split("---\na: 1\n...\nbody")
        XCTAssertEqual(fm?.entries.count, 1)
        XCTAssertEqual(body, "body")
    }

    func testHandlesCRLFAndBOM() {
        let (fm, body) = FrontMatter.split("\u{FEFF}---\r\ntitle: Hi\r\n---\r\nbody")
        XCTAssertEqual(fm?.entries, [.init(key: "title", value: .scalar("Hi"))])
        XCTAssertEqual(body, "body")
    }

    // MARK: - Values

    func testScalarsQuotesAndComments() {
        let fm = FrontMatter.split("""
        ---
        # a comment
        title: "Quoted: value"
        single: 'it''s'
        url: https://example.com/a#b
        time: 12:30
        note: plain # trailing comment
        empty:
        ---
        """).frontMatter
        XCTAssertEqual(fm?.entries, [
            .init(key: "title", value: .scalar("Quoted: value")),
            .init(key: "single", value: .scalar("it's")),
            .init(key: "url", value: .scalar("https://example.com/a#b")),
            .init(key: "time", value: .scalar("12:30")),
            .init(key: "note", value: .scalar("plain")),
            .init(key: "empty", value: .scalar("")),
        ])
    }

    func testInlineAndBlockLists() {
        let fm = FrontMatter.split("""
        ---
        tags: [swift, "mac, os", 'x']
        authors:
          - Ana
          - "Bo"
        flat:
        - one
        - two
        ---
        """).frontMatter
        XCTAssertEqual(fm?.entries, [
            .init(key: "tags", value: .list(["swift", "mac, os", "x"])),
            .init(key: "authors", value: .list(["Ana", "Bo"])),
            .init(key: "flat", value: .list(["one", "two"])),
        ])
    }

    func testBlockScalars() {
        let fm = FrontMatter.split("""
        ---
        literal: |
          line one
          line two
        folded: >
          a
          b
        ---
        """).frontMatter
        XCTAssertEqual(fm?.entries, [
            .init(key: "literal", value: .scalar("line one\nline two")),
            .init(key: "folded", value: .scalar("a b")),
        ])
    }

    func testNestedMapIsKeptRaw() {
        let fm = FrontMatter.split("""
        ---
        author:
          name: Ana
          email: a@b.c
        ---
        """).frontMatter
        XCTAssertEqual(fm?.entries, [.init(key: "author", value: .raw("name: Ana\nemail: a@b.c"))])
    }

    func testNonMappingFallsBackToRawCodeBlock() {
        let fm = FrontMatter.split("---\n- a\n- b\n---\n").frontMatter
        XCTAssertEqual(fm?.entries, [])
        XCTAssertTrue(fm?.html.contains("<pre class=\"front-matter-raw\">") ?? false)
    }

    // MARK: - HTML

    func testHTMLEscapesKeysAndValues() {
        let html = FrontMatter.split("---\n<k>: <script>\"&\"</script>\ntags: [<b>]\n---\n").frontMatter?.html ?? ""
        XCTAssertTrue(html.hasPrefix("<table class=\"front-matter\">"))
        XCTAssertFalse(html.contains("<script>"))
        XCTAssertFalse(html.contains("<b>"))
        XCTAssertTrue(html.contains("&lt;k&gt;"))
        XCTAssertTrue(html.contains("<span class=\"front-matter-tag\">&lt;b&gt;</span>"))
    }

    func testEmptyBlockRendersNothing() {
        XCTAssertEqual(FrontMatter.split("---\n---\nbody").frontMatter?.html, "")
    }

    // MARK: - TOC

    func testTOCIgnoresFrontMatterComments() {
        let items = TOCItem.extract(from: "---\n# comment\ntitle: x\n---\n# Real")
        XCTAssertEqual(items.map(\.text), ["Real"])
    }
}
