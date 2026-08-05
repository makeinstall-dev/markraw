// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import WebKit
import AppKit

/// Abstraction over "turn an HTML page into PDF data". Behind a protocol so the
/// export orchestration in `AppState` can be unit-tested with a fake that
/// returns canned bytes, without spinning up a real `WKWebView`.
protocol PDFRenderer {
    /// Render `html` to PDF data. `baseDirectory` is the directory the page is
    /// loaded from so relative image paths resolve; `width` is the page content
    /// width in points; `isDark` is the export theme's darkness, used to pin the
    /// web view's appearance. The completion is always called on the main thread.
    func renderPDF(html: String,
                   baseDirectory: URL?,
                   width: Double,
                   isDark: Bool,
                   completion: @escaping (Result<Data, Error>) -> Void)
}

/// Production renderer: loads the HTML into an off-screen `WKWebView` and uses
/// `createPDF` once the page finishes laying out. Renders off-screen (rather
/// than snapshotting the live preview) so the PDF is independent of the user's
/// scroll position, in-file search highlights, and on-screen theme — it always
/// reflects the document and the configured export theme.
final class LiveWebViewPDFRenderer: NSObject, PDFRenderer, WKNavigationDelegate {
    private var webView: WKWebView?
    private var completion: ((Result<Data, Error>) -> Void)?
    private var tempFile: URL?
    /// Keeps the renderer alive across the async load/createPDF round trip even
    /// if the caller drops its reference.
    private var selfRef: LiveWebViewPDFRenderer?

    func renderPDF(html: String,
                   baseDirectory: URL?,
                   width: Double,
                   isDark: Bool,
                   completion: @escaping (Result<Data, Error>) -> Void) {
        self.completion = completion
        self.selfRef = self

        let frame = NSRect(x: 0, y: 0, width: max(width, 320), height: 600)
        let config = WKWebViewConfiguration()
        let wv = WKWebView(frame: frame, configuration: config)
        // Pin the appearance to the export theme so the bundled CSS, which keys
        // its color variables off `prefers-color-scheme` (not our data-color-mode
        // attribute), resolves to the right palette — otherwise a light export
        // under a dark system appearance paints tables/borders dark.
        wv.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        wv.navigationDelegate = self
        self.webView = wv

        let dir = baseDirectory ?? FileManager.default.temporaryDirectory
        // Unique name so two simultaneous exports from the same folder (e.g.
        // two windows) can't overwrite each other's page mid-load.
        let temp = dir.appendingPathComponent(".markraw-pdf-export-\(UUID().uuidString).html")
        do {
            try html.write(to: temp, atomically: true, encoding: .utf8)
            self.tempFile = temp
            wv.loadFileURL(temp, allowingReadAccessTo: dir)
        } catch {
            finish(.failure(error))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Give marked.js / highlight.js and local images a beat to settle before
        // capturing, so code highlighting and images make it into the PDF.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.completion != nil else { return }
            let config = WKPDFConfiguration() // nil rect → capture the full content
            webView.createPDF(configuration: config) { [weak self] result in
                switch result {
                case .success(let data): self?.finish(.success(data))
                case .failure(let error): self?.finish(.failure(error))
                }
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
        if let temp = tempFile {
            try? FileManager.default.removeItem(at: temp)
            tempFile = nil
        }
        let callback = completion
        completion = nil
        webView = nil
        callback?(result)
        selfRef = nil
    }
}
