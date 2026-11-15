// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
@testable import Markraw

/// In-file search stays current while the document is re-rendered in place
/// (split-mode typing): `MarkdownWebView`'s fast path re-renders via JS, with
/// no navigation, so it must re-run the active search itself.
@MainActor
final class SplitSearchRefreshTests: XCTestCase, WKNavigationDelegate {
    private var loaded: XCTestExpectation?
    private var handler: PreviewSchemeHandler!
    private var updates: [(count: Int, active: Int)] = []

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { loaded?.fulfill() }
    }

    private func load(_ markdown: String) async throws -> WKWebView {
        let dir = FileManager.default.temporaryDirectory
        let html = HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100, fileDir: dir.path)
        handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 400), configuration: config)
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.load(URLRequest(url: handler.serve(html: html, pagePath: dir.appendingPathComponent("doc.md").path,
                                                   readableRoot: dir)))
        await fulfillment(of: [loaded!], timeout: 10)
        return webView
    }

    private func coordinator(_ markdown: String) -> MarkdownWebView.Coordinator {
        let view = MarkdownWebView(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                                   searchQuery: "", currentFileURL: nil,
                                   onMatchUpdate: { [weak self] count, active in self?.updates.append((count, active)) })
        return MarkdownWebView.Coordinator(parent: view)
    }

    /// Waits for the `n`th match update reported to the owner (the counter).
    private func update(_ n: Int) async throws -> (count: Int, active: Int) {
        for _ in 0..<200 where updates.count < n {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertGreaterThanOrEqual(updates.count, n, "no match update")
        return updates.count >= n ? updates[n - 1] : (-99, -99)
    }

    @discardableResult
    private func js(_ webView: WKWebView, _ body: String) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: [:], contentWorld: .page)
    }

    /// The fast path itself, as `updateNSView` calls it for a same-file
    /// content change (typing, or a reload from disk).
    private func fastPathEdit(_ c: MarkdownWebView.Coordinator, _ wv: WKWebView, to markdown: String, query: String) {
        c.applyLiveEdit(markdown: markdown, fileDir: "", showFrontMatter: true, searchQuery: query, in: wv)
    }

    private func marks(_ wv: WKWebView) async throws -> [Any]? {
        try await js(wv, """
            const m = Array.from(document.querySelectorAll('mark.search-hl'));
            return [m.length, m.findIndex(x => x.classList.contains('active'))];
            """) as? [Any]
    }

    func testEditRefreshesCountAndMarksKeepingActiveIndex() async throws {
        let md = "alpha one\n\nalpha two\n"
        let wv = try await load(md)
        let c = coordinator(md)
        c.runSearch("alpha", in: wv)
        let first = try await update(1)
        XCTAssertEqual(first.count, 2)
        XCTAssertEqual(first.active, 0)
        c.runSearchNavigation(.next, in: wv)
        let nav = try await update(2)
        XCTAssertEqual(nav.active, 1)

        fastPathEdit(c, wv, to: "alpha one\n\nalpha two\n\nalpha three\n", query: "alpha")
        let refreshed = try await update(3)
        XCTAssertEqual(refreshed.count, 3)
        XCTAssertEqual(refreshed.active, 1, "the active match keeps its index")
        let m = try await marks(wv)
        XCTAssertEqual(m?[0] as? Int, 3)
        XCTAssertEqual(m?[1] as? Int, 1)
    }

    func testActiveIndexIsClampedWhenMatchesDisappear() async throws {
        let md = "beta beta beta\n"
        let wv = try await load(md)
        let c = coordinator(md)
        c.runSearch("beta", in: wv)
        _ = try await update(1)
        c.runSearchNavigation(.prev, in: wv) // wraps to the last (index 2)
        let nav = try await update(2)
        XCTAssertEqual(nav.active, 2)

        fastPathEdit(c, wv, to: "beta gamma\n", query: "beta")
        let refreshed = try await update(3)
        XCTAssertEqual(refreshed.count, 1)
        XCTAssertEqual(refreshed.active, 0)

        fastPathEdit(c, wv, to: "gamma\n", query: "beta")
        let none = try await update(4)
        XCTAssertEqual(none.count, 0)
        XCTAssertEqual(none.active, -1)
        let m = try await marks(wv)
        XCTAssertEqual(m?[0] as? Int, 0)
    }

    // A refresh neither scrolls to the active match nor resets the page to
    // the top: typing must not move the preview.
    func testEditKeepsPreviewScrollPosition() async throws {
        let filler = (1...80).map { "Paragraph \($0) filler text." }.joined(separator: "\n\n")
        let md = "alpha at the top\n\n\(filler)\n"
        let wv = try await load(md)
        let c = coordinator(md)
        c.runSearch("alpha", in: wv)
        _ = try await update(1)
        try await js(wv, "window.scrollTo(0, 1500)")
        let before = try await js(wv, "return window.scrollY") as? Double
        XCTAssertEqual(before, 1500)

        fastPathEdit(c, wv, to: md + "\nalpha at the end\n", query: "alpha")
        let refreshed = try await update(2)
        XCTAssertEqual(refreshed.count, 2)
        try await Task.sleep(nanoseconds: 300_000_000) // past any smooth scroll
        let after = try await js(wv, "return window.scrollY") as? Double
        XCTAssertEqual(after, 1500)
    }

    func testNoSearchMeansNoMarksAfterEdit() async throws {
        let md = "alpha\n"
        let wv = try await load(md)
        let c = coordinator(md)
        fastPathEdit(c, wv, to: "alpha alpha\n", query: "")
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(updates.isEmpty)
        let m = try await marks(wv)
        XCTAssertEqual(m?[0] as? Int, 0)
    }

    func testSearchAfterRerenderDecision() {
        typealias C = MarkdownWebView.Coordinator
        XCTAssertEqual(C.searchAfterRerender(query: "", current: ""), .none)
        XCTAssertEqual(C.searchAfterRerender(query: "a", current: "a"), .refresh)
        XCTAssertEqual(C.searchAfterRerender(query: "ab", current: "a"), .fresh)
        XCTAssertEqual(C.searchAfterRerender(query: "", current: "a"), .fresh) // a clear
    }

    // MARK: Editor side (one NSTextView reused across tabs)

    private func editor(_ text: String) -> (MarkdownEditorView.Coordinator, NSTextView) {
        let c = MarkdownEditorView.Coordinator(parent: MarkdownEditorView(text: .constant(text)))
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        tv.string = text
        c.textView = tv
        return (c, tv)
    }

    private let docA = URL(fileURLWithPath: "/tmp/a.md")
    private let docB = URL(fileURLWithPath: "/tmp/b.md")

    func testEditorKeepsActiveMatchWhileTypingAndOnReload() {
        let (c, tv) = editor("alpha alpha alpha")
        c.updateSearch(query: "alpha", document: docA, textChanged: true)
        XCTAssertEqual(c.activeMatchIndex, 0)
        c.nextMatch()
        XCTAssertEqual(c.activeMatchIndex, 1)

        // Typing: the text view changed itself; the matches went stale.
        tv.string = "alpha alpha alpha alpha"
        c.searchMatchesStale = true
        c.updateSearch(query: "alpha", document: docA, textChanged: false)
        XCTAssertEqual(c.activeMatchIndex, 1)

        // Reload from disk: new text pushed in for the same document.
        tv.string = "alpha x alpha"
        c.updateSearch(query: "alpha", document: docA, textChanged: true)
        XCTAssertEqual(c.activeMatchIndex, 1, "the preview preserves on reload too")
    }

    // A tab switch pushes another document's text into the same text view:
    // the search starts over at its first match, like the preview's reload.
    func testEditorStartsOverOnTabSwitch() {
        let (c, tv) = editor("alpha alpha alpha")
        c.updateSearch(query: "alpha", document: docA, textChanged: true)
        c.nextMatch(); c.nextMatch()
        XCTAssertEqual(c.activeMatchIndex, 2)

        tv.string = "beta alpha alpha alpha"
        c.updateSearch(query: "alpha", document: docB, textChanged: true)
        XCTAssertEqual(c.activeMatchIndex, 0)
    }

    func testEditorPreserveDecision() {
        typealias C = MarkdownEditorView.Coordinator
        XCTAssertTrue(C.preservesActiveMatch(query: "a", lastQuery: "a", document: docA, lastDocument: docA))
        XCTAssertFalse(C.preservesActiveMatch(query: "a", lastQuery: "a", document: docB, lastDocument: docA))
        XCTAssertFalse(C.preservesActiveMatch(query: "ab", lastQuery: "a", document: docA, lastDocument: docA))
        XCTAssertFalse(C.preservesActiveMatch(query: "a", lastQuery: "a", document: docA, lastDocument: nil))
    }

    func testEditorActiveIndexRule() {
        typealias C = MarkdownEditorView.Coordinator
        XCTAssertEqual(C.activeIndex(previous: 1, count: 3, preserve: true), 1)
        XCTAssertEqual(C.activeIndex(previous: 2, count: 1, preserve: true), 0)
        XCTAssertEqual(C.activeIndex(previous: -1, count: 2, preserve: true), 0)
        XCTAssertEqual(C.activeIndex(previous: 2, count: 3, preserve: false), 0)
        XCTAssertEqual(C.activeIndex(previous: 1, count: 0, preserve: true), -1)
    }
}
