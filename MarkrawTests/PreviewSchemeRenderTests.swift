// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
import PDFKit
@testable import Markraw

/// End-to-end: a real WKWebView loads the page through the scheme handler,
/// relative images inside the document's folder load, images outside it don't,
/// and nothing is written to the folder.
@MainActor
final class PreviewSchemeRenderTests: XCTestCase, WKNavigationDelegate {
    private var root: URL!
    private var loaded: XCTestExpectation?

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("PreviewSchemeRenderTests-\(UUID().uuidString)")
        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("My Docs/img"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("outside"), withIntermediateDirectories: true)
        // Smallest valid PNG (1×1).
        let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!
        try png.write(to: root.appendingPathComponent("My Docs/img/inside.png"))
        try png.write(to: root.appendingPathComponent("outside/secret.png"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { loaded?.fulfill() }
    }

    func testRendersImagesInsideFolderOnlyWithoutWritingFiles() async throws {
        let docDir = root.appendingPathComponent("My Docs")
        let docURL = docDir.appendingPathComponent("README.md")
        let markdown = "![in](img/inside.png)\n\n![out](../outside/secret.png)\n"
        let html = HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: docDir.path)

        let handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 600, height: 400), configuration: config)
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.load(URLRequest(url: handler.serve(html: html, pagePath: docURL.path, readableRoot: docDir)))
        await fulfillment(of: [loaded!], timeout: 10)

        // Wait for both images to settle (loaded or errored).
        var widths: [Int] = []
        for _ in 0..<50 {
            let result = try await webView.evaluateJavaScript(
                "Array.from(document.images).every(i => i.complete) ? Array.from(document.images).map(i => i.naturalWidth) : null")
            if let array = result as? [Int] { widths = array; break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }

        XCTAssertEqual(widths, [1, 0], "inside image should load, outside image should be blocked")
        let entries = try FileManager.default.contentsOfDirectory(atPath: docDir.path)
        XCTAssertEqual(Set(entries), ["img"], "nothing may be written next to the document")
    }

    // With the readable root widened to the enclosing (open) folder, a `../`
    // image elsewhere in the repo loads — e.g. a plugin README pointing at
    // `../../docs/assets/x.png`.
    func testParentRelativeImageLoadsWhenRootIsEnclosingFolder() async throws {
        let docDir = root.appendingPathComponent("My Docs")
        let docURL = docDir.appendingPathComponent("README.md")
        let html = HTMLRenderer.page(markdown: "![out](../outside/secret.png)\n",
                                     themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: docDir.path)
        let handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 600, height: 400), configuration: config)
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.load(URLRequest(url: handler.serve(html: html, pagePath: docURL.path, readableRoot: root)))
        await fulfillment(of: [loaded!], timeout: 10)

        var widths: [Int] = []
        for _ in 0..<50 {
            let result = try await webView.evaluateJavaScript(
                "Array.from(document.images).every(i => i.complete) ? Array.from(document.images).map(i => i.naturalWidth) : null")
            if let array = result as? [Int] { widths = array; break }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertEqual(widths, [1], "image inside the readable root (but outside the doc's folder) should load")
    }

    // PDF export renders through the same handler, also without temp files.
    func testPDFExportWritesNoTempFile() async throws {
        let docDir = root.appendingPathComponent("My Docs")
        let html = HTMLRenderer.page(markdown: "# Title\n\n![in](img/inside.png)\n",
                                     themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: docDir.path)
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: docDir, readableRoot: nil, options: .a4Plain) {
                continuation.resume(with: $0)
            }
        }
        XCTAssertEqual(data.prefix(4), Data("%PDF".utf8))
        let entries = try FileManager.default.contentsOfDirectory(atPath: docDir.path)
        XCTAssertEqual(Set(entries), ["img"])
    }

    // The PDF is captured after the async Mermaid render, not before: it
    // contains the drawn diagram's labels, not the fence source.
    func testPDFExportWaitsForDiagram() async throws {
        let docDir = root.appendingPathComponent("My Docs")
        let md = "# Flow\n\n```mermaid\ngraph TD\n  A[Alphanode] --> B[Betanode]\n```\n"
        let html = HTMLRenderer.page(markdown: md, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: docDir.path)
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: docDir, readableRoot: nil, options: .a4Plain) {
                continuation.resume(with: $0)
            }
        }
        let text = try XCTUnwrap(PDFDocument(data: data)?.string)
        XCTAssertTrue(text.contains("Alphanode") && text.contains("Betanode"), text)
        XCTAssertFalse(text.contains("-->"), "diagram source must not be captured: \(text)")
        XCTAssertFalse(text.contains("graph TD"), text)
    }

    // Math is captured rendered (KaTeX markup), not as raw TeX.
    func testPDFExportWaitsForMath() async throws {
        let docDir = root.appendingPathComponent("My Docs")
        let html = HTMLRenderer.page(markdown: "Area $\\frac{a}{b}$ here.\n", themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: docDir.path)
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: docDir, readableRoot: nil, options: .a4Plain) {
                continuation.resume(with: $0)
            }
        }
        let text = try XCTUnwrap(PDFDocument(data: data)?.string)
        XCTAssertTrue(text.contains("Area"), text)
        XCTAssertFalse(text.contains("\\frac"), "TeX source must not be captured: \(text)")
    }

    // MARK: - Pagination

    private func exportPDF(_ markdown: String, options: PDFExportOptions = .a4Plain, fontSize: Double = 16) async throws -> PDFDocument {
        let html = HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: fontSize, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: root.path)
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: root, readableRoot: nil, options: options) {
                continuation.resume(with: $0)
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }

    private func pageSizes(_ document: PDFDocument) -> Set<String> {
        Set((0..<document.pageCount).compactMap { document.page(at: $0)?.bounds(for: .mediaBox) }
            .map { "\(Int($0.width.rounded()))x\(Int($0.height.rounded()))" })
    }

    private let paragraphs = (1...120).map { "Paragraph \($0) of the long document, with enough words to fill a line or two of the page." }
        .joined(separator: "\n\n")

    func testPDFIsSplitIntoPaperSizedPages() async throws {
        let a4 = try await exportPDF(paragraphs)
        XCTAssertGreaterThan(a4.pageCount, 2)
        XCTAssertEqual(pageSizes(a4), ["595x842"])

        var options = PDFExportOptions.a4Plain
        options.paperSize = .letter
        let letter = try await exportPDF(paragraphs, options: options)
        XCTAssertEqual(pageSizes(letter), ["612x792"])
    }

    func testPageBreakMarkerStartsNewPage() async throws {
        let without = try await exportPDF("First part.\n\nSecond part.\n")
        XCTAssertEqual(without.pageCount, 1)
        let with = try await exportPDF("First part.\n\n<div style=\"page-break-after: always\"></div>\n\nSecond part.\n")
        XCTAssertEqual(with.pageCount, 2)
        XCTAssertTrue(with.page(at: 0)?.string?.contains("First part") == true)
        XCTAssertTrue(with.page(at: 1)?.string?.contains("Second part") == true)
    }

    // A heading isn't left at the bottom of a page with its block on the next.
    func testHeadingStaysWithFollowingBlock() async throws {
        let code = "```\n" + (1...30).map { "code line \($0)" }.joined(separator: "\n") + "\n```\n"
        // Try several amounts of text before the heading, so that in some of
        // them the heading alone would fit at the end of a page.
        for fill in stride(from: 18, through: 30, by: 2) {
            let before = (1...fill).map { "Filler paragraph \($0)." }.joined(separator: "\n\n")
            let document = try await exportPDF(before + "\n\n## Orphanheading\n\n" + code)
            let pages = (0..<document.pageCount).compactMap { document.page(at: $0)?.string }
            let headingPage = try XCTUnwrap(pages.firstIndex { $0.contains("Orphanheading") })
            XCTAssertTrue(pages[headingPage].contains("code line 1"), "fill \(fill): heading on page \(headingPage + 1) without its code block")
        }
    }

    /// Where the first page's text starts: its distance from the top and
    /// from the left edge of the page, in points.
    private func textOrigin(_ markdown: String, options: PDFExportOptions = .a4Plain) async throws -> (top: CGFloat, left: CGFloat) {
        let document = try await exportPDF(markdown, options: options)
        let page = try XCTUnwrap(document.page(at: 0))
        let box = page.bounds(for: .mediaBox)
        let text = try XCTUnwrap(page.selection(for: box)).bounds(for: page)
        return (box.maxY - text.maxY, text.minX - box.minX)
    }

    // A document that starts with a heading starts as high on the page as
    // one that starts with a paragraph: the heading's wrapper doesn't bring
    // back the top margin GitHub's CSS removes from the first element.
    func testFirstHeadingHasNoExtraTopMargin() async throws {
        let heading = try await textOrigin("# Title\n\nText.\n").top
        let paragraph = try await textOrigin("Title\n\nText.\n").top
        XCTAssertEqual(heading, paragraph, accuracy: 14)
        XCTAssertEqual(paragraph, CGFloat(PDFExportOptions.Margins.normal.points), accuracy: 14)
    }

    // Each margins choice moves the text in from the top and the left by its
    // number of points.
    func testMarginsOptionSetsThePageMargins() async throws {
        for margins in PDFExportOptions.Margins.allCases {
            var options = PDFExportOptions.a4Plain
            options.margins = margins
            let origin = try await textOrigin("Plain first line.\n\nSecond paragraph.\n", options: options)
            XCTAssertEqual(origin.top, CGFloat(margins.points), accuracy: 8, "\(margins) top")
            XCTAssertEqual(origin.left, CGFloat(margins.points), accuracy: 8, "\(margins) left")
        }
    }

    // A code block that fits on a page isn't cut by a page break, wherever it
    // falls: the text before it is varied so that, unprotected, it would
    // straddle the end of the first page in some of the runs.
    func testCodeBlockIsNotSplitAcrossPages() async throws {
        let code = "```\n" + (1...30).map { "blockline \($0);" }.joined(separator: "\n") + "\n```\n"
        for fill in stride(from: 14, through: 30, by: 2) {
            let before = (1...fill).map { "Filler paragraph \($0)." }.joined(separator: "\n\n")
            let document = try await exportPDF(before + "\n\n" + code + "\nAfter the block.\n")
            let pages = (0..<document.pageCount).compactMap { document.page(at: $0)?.string }
            let withBlock = pages.indices.filter { pages[$0].contains("blockline") }
            XCTAssertEqual(withBlock.count, 1, "fill \(fill): code block on pages \(withBlock.map { $0 + 1 })")
        }
    }

    // A table longer than a page continues on the next one, but no row is
    // cut: each row's first and last line are on the same page.
    func testTableRowsAreNotSplitAcrossPages() async throws {
        let rows = (1...40).map { "| r\($0)top<br>middle<br>middle<br>r\($0)end | value \($0) |" }.joined(separator: "\n")
        let document = try await exportPDF("| Cell | Value |\n|---|---|\n" + rows + "\n")
        XCTAssertGreaterThan(document.pageCount, 1)
        let pages = (0..<document.pageCount).compactMap { document.page(at: $0)?.string }
        for row in 1...40 {
            let top = pages.firstIndex { $0.contains("r\(row)top") }
            let end = pages.firstIndex { $0.contains("r\(row)end") }
            XCTAssertNotNil(top, "row \(row) missing")
            XCTAssertEqual(top, end, "row \(row) is split across pages")
        }
    }

    // The page's font size sets the printed text size: the same document
    // takes more pages in 16 pt than in 9 pt.
    func testTextSizeChangesThePrintedSize() async throws {
        let small = try await exportPDF(paragraphs, fontSize: 9)
        let large = try await exportPDF(paragraphs, fontSize: 16)
        XCTAssertGreaterThan(large.pageCount, small.pageCount)
        XCTAssertTrue(small.string?.contains("Paragraph 120") == true)
        XCTAssertTrue(large.string?.contains("Paragraph 120") == true)
    }

    func testLinksSurviveWithAndWithoutPageNumbers() async throws {
        let markdown = "[Site](https://example.com) and [more](https://example.org).\n\n" + paragraphs
        func links(_ document: PDFDocument) -> [URL] {
            (0..<document.pageCount).flatMap { document.page(at: $0)?.annotations ?? [] }.compactMap(\.url)
        }
        let plain = try await exportPDF(markdown)
        XCTAssertEqual(links(plain).count, 2)
        XCTAssertFalse(plain.page(at: 0)?.string?.contains("1 / \(plain.pageCount)") == true)

        var options = PDFExportOptions.a4Plain
        options.pageNumbers = true
        let numbered = try await exportPDF(markdown, options: options)
        XCTAssertEqual(numbered.pageCount, plain.pageCount)
        XCTAssertEqual(Set(links(numbered)), Set(links(plain)))
        for index in 0..<numbered.pageCount {
            let text = numbered.page(at: index)?.string ?? ""
            XCTAssertTrue(text.contains("\(index + 1) / \(numbered.pageCount)"), "page \(index + 1): \(text.suffix(40))")
        }
        XCTAssertTrue(numbered.string?.contains("Paragraph 120") == true)
    }

    // A long code line wraps instead of being cut at the page edge.
    func testLongCodeLineIsNotClipped() async throws {
        let line = (1...40).map { "word\($0)" }.joined(separator: " ")
        let document = try await exportPDF("```\n\(line) ENDMARK\n```\n")
        XCTAssertTrue(document.string?.contains("ENDMARK") == true)
    }

    func testExportLeavesNoTemporaryFile() async throws {
        let temp = FileManager.default.temporaryDirectory
        func leftovers() throws -> [String] {
            try FileManager.default.contentsOfDirectory(atPath: temp.path).filter { $0.hasPrefix("markraw-export-") }
        }
        let before = try leftovers()
        _ = try await exportPDF("# Title\n")
        XCTAssertEqual(try leftovers(), before)
    }

    private func pdfText(_ html: String, configure: (LiveWebViewPDFRenderer) -> Void = { _ in }) async throws -> String {
        let renderer = LiveWebViewPDFRenderer()
        configure(renderer)
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            renderer.renderPDF(html: html, baseDirectory: root, readableRoot: nil, options: .a4Plain) {
                continuation.resume(with: $0)
            }
        }
        return PDFDocument(data: data)?.string ?? ""
    }

    // Deterministic: the page finishes rendering well after load, and the
    // capture waits for it (a fixed delay would capture "before").
    func testPDFCaptureWaitsForRenderStateDone() async throws {
        let html = """
            <body data-render-state="pending"><p id="x">before</p><script>
            setTimeout(() => { x.textContent = 'after'; document.body.dataset.renderState = 'done'; }, 600);
            </script></body>
            """
        let text = try await pdfText(html)
        XCTAssertTrue(text.contains("after"), text)
    }

    // A render that never finishes can't hang the export.
    func testPDFCaptureTimesOut() async throws {
        let html = #"<body data-render-state="pending"><p>stuck</p></body>"#
        let text = try await pdfText(html) { $0.renderTimeout = 0.3 }
        XCTAssertTrue(text.contains("stuck"), text)
    }
}
