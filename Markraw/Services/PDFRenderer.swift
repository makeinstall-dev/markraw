// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import WebKit
import AppKit

/// Abstraction over "turn an HTML page into PDF data". Behind a protocol so the
/// export orchestration in `AppState` can be unit-tested with a fake that
/// returns canned bytes, without spinning up a real `WKWebView`.
protocol PDFRenderer {
    /// Render `html` to PDF data. `baseDirectory` is the directory the page is
    /// loaded from so relative image paths resolve; `readableRoot` is the
    /// directory local images may be loaded from (the open workspace folder
    /// containing the document, so `../` images work; defaults to
    /// `baseDirectory` when `nil`); `width` is the page content
    /// width in points; `isDark` is the export theme's darkness, used to pin the
    /// web view's appearance. The completion is always called on the main thread.
    func renderPDF(html: String,
                   baseDirectory: URL?,
                   readableRoot: URL?,
                   width: Double,
                   isDark: Bool,
                   completion: @escaping (Result<Data, Error>) -> Void)
}

/// Production renderer: loads the HTML into an off-screen `WKWebView` and uses
/// `createPDF` once the page has finished rendering (including async
/// diagrams/math). Renders off-screen (rather
/// than snapshotting the live preview) so the PDF is independent of the user's
/// scroll position, in-file search highlights, and on-screen theme — it always
/// reflects the document and the configured export theme.
final class LiveWebViewPDFRenderer: NSObject, PDFRenderer, WKNavigationDelegate {
    private var webView: WKWebView?
    private var completion: ((Result<Data, Error>) -> Void)?
    /// Serves the page from memory (no temp file next to the document).
    private let schemeHandler = PreviewSchemeHandler()
    /// Keeps the renderer alive across the async load/createPDF round trip even
    /// if the caller drops its reference.
    private var selfRef: LiveWebViewPDFRenderer?

    func renderPDF(html: String,
                   baseDirectory: URL?,
                   readableRoot: URL?,
                   width: Double,
                   isDark: Bool,
                   completion: @escaping (Result<Data, Error>) -> Void) {
        self.completion = completion
        self.selfRef = self

        let frame = NSRect(x: 0, y: 0, width: max(width, 320), height: 600)
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(schemeHandler, forURLScheme: PreviewSchemeHandler.scheme)
        let wv = WKWebView(frame: frame, configuration: config)
        // Pin the appearance to the export theme so the bundled CSS, which keys
        // its color variables off `prefers-color-scheme` (not our data-color-mode
        // attribute), resolves to the right palette — otherwise a light export
        // under a dark system appearance paints tables/borders dark.
        wv.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        wv.navigationDelegate = self
        self.webView = wv

        // A virtual page inside the document's folder, so relative images
        // resolve against it; it is never written to disk.
        let pagePath = (baseDirectory?.path ?? "") + "/markraw-pdf-export.html"
        let pageURL = schemeHandler.serve(html: html, pagePath: pagePath, readableRoot: readableRoot ?? baseDirectory)
        wv.load(URLRequest(url: pageURL))
    }

    /// How often, and for how long, to wait for the page's async rendering
    /// (lazily loaded Mermaid/KaTeX, fonts) before capturing anyway.
    static let renderPollInterval: TimeInterval = 0.05
    var renderTimeout: TimeInterval = 5

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // The page renders asynchronously when it has diagrams or math (the
        // libraries load on demand, Mermaid renders in promises), and marks
        // body[data-render-state="done"] when finished — a fixed delay would
        // race it. Poll for that, capturing anyway after a timeout so a
        // stuck render can't hang the export.
        waitForRender(webView, deadline: Date().addingTimeInterval(renderTimeout))
    }

    private func waitForRender(_ webView: WKWebView, deadline: Date) {
        guard completion != nil else { return }
        webView.evaluateJavaScript("document.body.dataset.renderState") { [weak self] result, _ in
            guard let self, self.completion != nil else { return }
            if result as? String == "done" || Date() >= deadline {
                self.capture(webView)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.renderPollInterval) { [weak self] in
                    self?.waitForRender(webView, deadline: deadline)
                }
            }
        }
    }

    private func capture(_ webView: WKWebView) {
        let config = WKPDFConfiguration() // nil rect → capture the full content
        webView.createPDF(configuration: config) { [weak self] result in
            switch result {
            case .success(let data): self?.finish(.success(data))
            case .failure(let error): self?.finish(.failure(error))
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(.failure(error))
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish(.failure(error))
    }

    private func finish(_ result: Result<Data, Error>) {
        let callback = completion
        completion = nil
        webView = nil
        callback?(result)
        selfRef = nil
    }
}
