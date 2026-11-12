// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
@testable import Markraw

/// The preview page relays `body[data-render-state]` to a `renderState`
/// message handler, which UI tests rely on (through the
/// `preview-render-state` accessibility element) to know a render is done.
@MainActor
final class RenderStateRelayTests: XCTestCase, WKNavigationDelegate, WKScriptMessageHandler {
    private var handler: PreviewSchemeHandler!
    private var states: [String] = []
    private var done: XCTestExpectation?

    nonisolated func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            guard let state = message.body as? String else { return }
            states.append(state)
            if state == "done" { done?.fulfill() }
        }
    }

    private func render(_ markdown: String) async throws -> WKWebView {
        let dir = FileManager.default.temporaryDirectory
        let html = HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: dir.path)
        handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        config.userContentController.add(self, name: "renderState")
        addTeardownBlock { config.userContentController.removeAllScriptMessageHandlers() }
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: config)
        done = expectation(description: "renderState done")
        webView.load(URLRequest(url: handler.serve(html: html, pagePath: dir.appendingPathComponent("doc.md").path,
                                                   readableRoot: dir)))
        await fulfillment(of: [done!], timeout: 10)
        return webView
    }

    func testPlainDocumentReportsDone() async throws {
        let webView = try await render("# Title\n\nText.")
        XCTAssertEqual(states.last, "done")
        let attribute = try await webView.evaluateJavaScript("document.body.dataset.renderState") as? String
        XCTAssertEqual(attribute, "done")
    }

    func testMathDocumentReportsPendingThenDone() async throws {
        _ = try await render("Inline $x^2$ math.")
        XCTAssertEqual(states.first, "pending")
        XCTAssertEqual(states.last, "done")
    }
}
