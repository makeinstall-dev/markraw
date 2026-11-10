// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
@testable import Markraw

/// GitHub alert blockquotes (`> [!NOTE]` …) rendered by `markraw-render.js`
/// in a real WKWebView, through the production page and CSP.
@MainActor
final class AlertRenderTests: XCTestCase, WKNavigationDelegate {
    private var loaded: XCTestExpectation?
    private var handler: PreviewSchemeHandler!

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { loaded?.fulfill() }
    }

    private func load(_ markdown: String, theme: MarkdownTheme = .githubLight, standalone: Bool = false) async throws -> WKWebView {
        let dir = FileManager.default.temporaryDirectory
        let html = HTMLRenderer.page(markdown: markdown, themeColors: theme.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: standalone ? "" : dir.path, standalone: standalone)
        let webView: WKWebView
        loaded = expectation(description: "page loaded")
        if standalone {
            // As opened in a browser: no scheme handler, no assets host.
            webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
            webView.navigationDelegate = self
            webView.loadHTMLString(html, baseURL: nil)
        } else {
            handler = PreviewSchemeHandler()
            let config = WKWebViewConfiguration()
            config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
            webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: config)
            webView.navigationDelegate = self
            webView.load(URLRequest(url: handler.serve(html: html, pagePath: dir.appendingPathComponent("doc.md").path,
                                                       readableRoot: dir)))
        }
        await fulfillment(of: [loaded!], timeout: 10)
        return webView
    }

    @discardableResult
    private func js(_ webView: WKWebView, _ body: String, _ args: [String: Any] = [:]) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: args, contentWorld: .page)
    }

    /// `[type, title, body text]` for each alert `marked` produces from `md`.
    private func alerts(_ webView: WKWebView, _ md: String) async throws -> [[String]] {
        try await js(webView, """
            const div = document.createElement('div');
            div.innerHTML = marked.parse(md);
            return Array.from(div.querySelectorAll('.markdown-alert')).map(a => {
                const type = Array.from(a.classList).find(c => c.startsWith('markdown-alert-')).slice(15);
                const title = a.querySelector(':scope > p.markdown-alert-title');
                const body = Array.from(a.children).filter(c => c !== title).map(c => c.textContent).join('|');
                return [type, title ? title.textContent : '', body.trim()];
            });
            """, ["md": md]) as? [[String]] ?? []
    }

    func testEachTypeRendersGitHubMarkup() async throws {
        let wv = try await load("x")
        let expected = [("NOTE", "note", "Note", "info"), ("TIP", "tip", "Tip", "light-bulb"),
                        ("IMPORTANT", "important", "Important", "report"),
                        ("WARNING", "warning", "Warning", "alert"), ("CAUTION", "caution", "Caution", "stop")]
        for (marker, type, title, icon) in expected {
            let md = "> [!\(marker)]\n> Body *text*.\n"
            let result = try await alerts(wv, md)
            XCTAssertEqual(result, [[type, title, "Body text."]], marker)
            let markup = try await js(wv, """
                const div = document.createElement('div');
                div.innerHTML = marked.parse(md);
                const a = div.firstElementChild;
                return [a.tagName, a.className, a.firstElementChild.className,
                        a.querySelector('.markdown-alert-title > svg').getAttribute('class'),
                        div.querySelectorAll('blockquote').length, div.textContent.includes('[!')];
                """, ["md": md]) as? [Any]
            XCTAssertEqual(markup?[0] as? String, "DIV")
            XCTAssertEqual(markup?[1] as? String, "markdown-alert markdown-alert-\(type)")
            XCTAssertEqual(markup?[2] as? String, "markdown-alert-title")
            XCTAssertEqual(markup?[3] as? String, "octicon octicon-\(icon) mr-2")
            XCTAssertEqual(markup?[4] as? Int, 0)
            XCTAssertEqual(markup?[5] as? Bool, false, "the marker must not reach the rendered text")
        }
    }

    func testMarkerIsCaseInsensitive() async throws {
        let wv = try await load("x")
        let a = try await alerts(wv, "> [!note]\n> a\n")
        XCTAssertEqual(a, [["note", "Note", "a"]])
        let b = try await alerts(wv, "> [!WaRnInG]\n> b\n")
        XCTAssertEqual(b, [["warning", "Warning", "b"]])
    }

    func testBodyFormsAndWhitespace() async throws {
        let wv = try await load("x")
        // Body as a separate paragraph: no empty <p> left behind.
        let html = try await js(wv, "return marked.parse('> [!TIP]\\n>\\n> one\\n>\\n> two\\n')") as? String
        XCTAssertTrue(html?.contains("</p>\n<p>one</p>") == true, html ?? "nil")
        XCTAssertFalse(html?.contains("<p></p>") == true, html ?? "nil")
        let multi = try await alerts(wv, "> [!TIP]\n>\n> one\n>\n> two\n")
        XCTAssertEqual(multi, [["tip", "Tip", "one|two"]])
        // Trailing whitespace after the marker (two spaces = a hard break).
        let trailing = try await alerts(wv, "> [!NOTE]  \n> a\n")
        XCTAssertEqual(trailing, [["note", "Note", "a"]])
        // Block content in the body.
        let list = try await alerts(wv, "> [!IMPORTANT]\n> - x\n> - y\n")
        XCTAssertEqual(list, [["important", "Important", "x\ny"]])
        // Two alerts in a row.
        let two = try await alerts(wv, "> [!NOTE]\n> a\n\n> [!CAUTION]\n> b\n")
        XCTAssertEqual(two.map { $0[0] }, ["note", "caution"])
    }

    func testNotAnAlertStaysBlockquote() async throws {
        let wv = try await load("x")
        let cases = [
            "> [!FOO]\n> unknown type\n",
            "> [!NOTE] text on the marker line\n",
            "> [!NOTE]\n",                          // no body
            "> first line\n> [!NOTE]\n> body\n",    // marker not first
            "> > [!NOTE]\n> > nested in a quote\n",
            "- > [!NOTE]\n  > nested in a list\n",
            "> [! NOTE]\n> body\n",
            "> `[!NOTE]`\n> body\n",
            "[!NOTE]\nnot a quote\n",
        ]
        for md in cases {
            let result = try await alerts(wv, md)
            XCTAssertEqual(result, [], "markdown: \(md.debugDescription)")
        }
        // The plain ones keep their text (and their blockquote).
        let kept = try await js(wv, "return marked.parse('> [!FOO]\\n> x\\n')") as? String
        XCTAssertTrue(kept?.contains("<blockquote>") == true && kept?.contains("[!FOO]") == true, kept ?? "nil")
        // A nested quote whose outer quote is an alert: only the outer converts.
        let outer = try await alerts(wv, "> [!NOTE]\n> outer\n>\n> > [!TIP]\n> > inner\n")
        XCTAssertEqual(outer.map { $0[0] }, ["note"])
    }

    // `[!note]` defined as a link reference renders as a link, not as the
    // marker text: the alert falls back to a plain blockquote.
    func testLinkDefinitionMarkerStaysBlockquote() async throws {
        let wv = try await load("x")
        let md = "> [!note]\n> body\n\n[!note]: https://example.com\n"
        let result = try await alerts(wv, md)
        XCTAssertEqual(result, [])
        let html = try await js(wv, "return marked.parse(md)", ["md": md]) as? String
        XCTAssertTrue(html?.contains("<blockquote>") == true, html ?? "nil")
        XCTAssertTrue(html?.contains("href=\"https://example.com\"") == true, html ?? "nil")
    }

    // Raw HTML in an alert body is passed through exactly as in a plain
    // blockquote (marked's own handling — the alert adds nothing).
    func testRawHTMLInBodyMatchesPlainBlockquote() async throws {
        let wv = try await load("x")
        let body = "> Press <kbd>Ctrl</kbd> and <em>wait</em>.\n>\n> <details><summary>More</summary>hidden</details>\n"
        let result = try await js(wv, """
            const a = document.createElement('div');
            a.innerHTML = marked.parse('> [!TIP]\\n' + body);
            const q = document.createElement('div');
            q.innerHTML = marked.parse(body);
            const alert = a.querySelector('.markdown-alert');
            alert.querySelector('.markdown-alert-title').remove();
            return [alert.innerHTML.trim(), q.querySelector('blockquote').innerHTML.trim(),
                    alert.querySelectorAll('kbd, details summary').length];
            """, ["body": body]) as? [Any]
        XCTAssertEqual(result?[0] as? String, result?[1] as? String)
        XCTAssertEqual(result?[2] as? Int, 2)
    }

    // Search sees the title (as rendered text, like GitHub) but never the
    // marker, and the editor's count for the type word over the source agrees.
    func testSearchSeesTitleNotMarker() async throws {
        let md = "> [!NOTE]\n> Remember this.\n"
        let wv = try await load(md)
        let result = try await js(wv, """
            const a = await requestSearch('note');
            const b = await requestSearch('[!');
            const c = await requestSearch('remember');
            return [a.count, b.count, c.count];
            """) as? [Int]
        XCTAssertEqual(result, [1, 0, 1])
        XCTAssertEqual(md.lowercased().components(separatedBy: "note").count - 1, 1)
    }

    func testHeadingInsideAlertKeepsSlug() async throws {
        let wv = try await load("> [!NOTE]\n> ## Inside heading\n")
        let id = try await js(wv, "return document.querySelector('.markdown-alert h2').id") as? String
        XCTAssertEqual(id, "inside-heading")
    }

    private func titleColor(_ wv: WKWebView, _ type: String) async throws -> String? {
        try await js(wv, "return getComputedStyle(document.querySelector('.markdown-alert-\(type) .markdown-alert-title')).color") as? String
    }

    // Colors follow the markdown theme, not the web view's appearance (which
    // the test host leaves light), in the app page and the standalone export.
    func testAlertColorsFollowTheTheme() async throws {
        let md = "> [!NOTE]\n> a\n\n> [!CAUTION]\n> b\n"
        let light = try await load(md, theme: .githubLight)
        let lightNote = try await titleColor(light, "note")
        let lightCaution = try await titleColor(light, "caution")
        XCTAssertEqual(lightNote, "rgb(9, 105, 218)")
        XCTAssertEqual(lightCaution, "rgb(209, 36, 47)")
        let dark = try await load(md, theme: .githubDark)
        let darkNote = try await titleColor(dark, "note")
        let darkCaution = try await titleColor(dark, "caution")
        XCTAssertEqual(darkNote, "rgb(68, 147, 248)")
        XCTAssertEqual(darkCaution, "rgb(248, 81, 73)")
        let border = try await js(dark, "return getComputedStyle(document.querySelector('.markdown-alert-note')).borderLeftColor") as? String
        XCTAssertEqual(border, "rgb(31, 111, 235)")
    }

    func testStandaloneExportRendersAlertWithPinnedColors() async throws {
        let wv = try await load("# Doc\n\n> [!WARNING]\n> Careful.\n", theme: .githubDark, standalone: true)
        let result = try await js(wv, """
            const a = document.querySelector('.markdown-alert-warning');
            return [a ? a.querySelector('.markdown-alert-title').textContent : null,
                    document.getElementById('content').textContent.includes('[!WARNING]')];
            """) as? [Any]
        XCTAssertEqual(result?[0] as? String, "Warning")
        XCTAssertEqual(result?[1] as? Bool, false)
        let color = try await titleColor(wv, "warning")
        XCTAssertEqual(color, "rgb(210, 153, 34)")
    }
}
