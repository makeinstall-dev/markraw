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
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: docDir, readableRoot: nil, width: 600, isDark: false) {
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
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: docDir, readableRoot: nil, width: 600, isDark: false) {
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
            LiveWebViewPDFRenderer().renderPDF(html: html, baseDirectory: docDir, readableRoot: nil, width: 600, isDark: false) {
                continuation.resume(with: $0)
            }
        }
        let text = try XCTUnwrap(PDFDocument(data: data)?.string)
        XCTAssertTrue(text.contains("Area"), text)
        XCTAssertFalse(text.contains("\\frac"), "TeX source must not be captured: \(text)")
    }

    private func pdfText(_ html: String, configure: (LiveWebViewPDFRenderer) -> Void = { _ in }) async throws -> String {
        let renderer = LiveWebViewPDFRenderer()
        configure(renderer)
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            renderer.renderPDF(html: html, baseDirectory: root, readableRoot: nil, width: 600, isDark: false) {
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
