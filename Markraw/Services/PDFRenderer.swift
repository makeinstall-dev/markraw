// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import WebKit
import AppKit
import PDFKit

/// Abstraction over "turn an HTML page into PDF data". Behind a protocol so the
/// export orchestration in `AppState` can be unit-tested with a fake that
/// returns canned bytes, without spinning up a real `WKWebView`.
protocol PDFRenderer {
    /// Render `html` to PDF data. `baseDirectory` is the directory the page is
    /// loaded from so relative image paths resolve; `readableRoot` is the
    /// directory local images may be loaded from (the open workspace folder
    /// containing the document, so `../` images work; defaults to
    /// `baseDirectory` when `nil`); `options` gives the paper size, margins
    /// and whether pages are numbered. The completion is always called on the
    /// main thread.
    func renderPDF(html: String,
                   baseDirectory: URL?,
                   readableRoot: URL?,
                   options: PDFExportOptions,
                   completion: @escaping (Result<Data, Error>) -> Void)
}

/// Production renderer: loads the HTML into an off-screen `WKWebView` and, once
/// the page has finished rendering (including async diagrams/math), runs
/// WebKit's print operation saving to a PDF. Print layout paginates the
/// document onto real pages and honors the page's `@media print` break rules,
/// which `createPDF` (a capture of the laid-out page) doesn't. Renders
/// off-screen (rather than printing the live preview) so the PDF is independent
/// of the user's scroll position, in-file search highlights, and on-screen
/// theme.
final class LiveWebViewPDFRenderer: NSObject, PDFRenderer, WKNavigationDelegate {
    private var webView: WKWebView?
    private var completion: ((Result<Data, Error>) -> Void)?
    private var options: PDFExportOptions?
    /// Serves the page from memory (no temp file next to the document).
    private let schemeHandler = PreviewSchemeHandler()
    /// The print operation is modal for a window; this one is never shown.
    private var hostWindow: NSWindow?
    /// Where the print operation saves; read into memory and deleted.
    private var outputURL: URL?
    /// Keeps the renderer alive across the async load/print round trip even
    /// if the caller drops its reference.
    private var selfRef: LiveWebViewPDFRenderer?

    func renderPDF(html: String,
                   baseDirectory: URL?,
                   readableRoot: URL?,
                   options: PDFExportOptions,
                   completion: @escaping (Result<Data, Error>) -> Void) {
        self.completion = completion
        self.options = options
        self.selfRef = self

        let contentWidth = options.paperSize.size.width - 2 * options.margins.points
        let frame = NSRect(x: 0, y: 0, width: max(contentWidth, 320), height: 600)
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(schemeHandler, forURLScheme: PreviewSchemeHandler.scheme)
        // Code blocks, table stripes and alerts are backgrounds; print leaves
        // them out unless asked.
        config.preferences.shouldPrintBackgrounds = true
        let wv = WKWebView(frame: frame, configuration: config)
        // PDF export is light only. Pin the appearance so the bundled CSS,
        // which keys its color variables off `prefers-color-scheme`, doesn't
        // paint tables/borders dark under a dark system appearance.
        wv.appearance = NSAppearance(named: .aqua)
        wv.navigationDelegate = self
        self.webView = wv

        // A virtual page inside the document's folder, so relative images
        // resolve against it; it is never written to disk.
        let pagePath = (baseDirectory?.path ?? "") + "/markraw-pdf-export.html"
        let pageURL = schemeHandler.serve(html: html, pagePath: pagePath, readableRoot: readableRoot ?? baseDirectory)
        wv.load(URLRequest(url: pageURL))
    }

    /// How often, and for how long, to wait for the page's async rendering
    /// (lazily loaded Mermaid/KaTeX, fonts) before printing anyway.
    static let renderPollInterval: TimeInterval = 0.05
    var renderTimeout: TimeInterval = 5

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // The page renders asynchronously when it has diagrams or math (the
        // libraries load on demand, Mermaid renders in promises), and marks
        // body[data-render-state="done"] when finished — a fixed delay would
        // race it. Poll for that, printing anyway after a timeout so a
        // stuck render can't hang the export.
        waitForRender(webView, deadline: Date().addingTimeInterval(renderTimeout))
    }

    private func waitForRender(_ webView: WKWebView, deadline: Date) {
        guard completion != nil else { return }
        webView.evaluateJavaScript("document.body.dataset.renderState") { [weak self] result, _ in
            guard let self, self.completion != nil else { return }
            if result as? String == "done" || Date() >= deadline {
                self.keepHeadingsWithNextBlock(webView)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.renderPollInterval) { [weak self] in
                    self?.waitForRender(webView, deadline: deadline)
                }
            }
        }
    }

    /// WebKit's print layout ignores `break-after: avoid`, so a heading can be
    /// left alone at the bottom of a page. It does honor `break-inside: avoid`:
    /// this moves each top-level heading, any headings right after it and the
    /// next block into a `div.keep-together` (styled in `HTMLRenderer`'s print
    /// rules). It ignores `break-inside: avoid` on table rows and cells too,
    /// so each cell's content is wrapped the same way, which keeps a row on
    /// one page. Only the export page is changed, never the preview.
    static let keepTogetherScript = """
        (function () {
            var root = document.getElementById('content');
            if (!root) return 0;
            var isHeading = function (el) { return /^H[1-6]$/.test(el.tagName); };
            var count = 0;
            Array.prototype.slice.call(root.children).forEach(function (h) {
                if (h.parentNode !== root || !isHeading(h)) return;
                var group = [h], el = h.nextElementSibling;
                while (el && isHeading(el)) { group.push(el); el = el.nextElementSibling; }
                if (!el) return;
                group.push(el);
                var wrapper = document.createElement('div');
                wrapper.className = 'keep-together';
                root.insertBefore(wrapper, h);
                group.forEach(function (g) { wrapper.appendChild(g); });
                count++;
            });
            // Rows: `break-inside: avoid` on `tr`/`td` isn't honored either,
            // so each cell's content goes into a block that is.
            Array.prototype.slice.call(root.querySelectorAll('td, th')).forEach(function (cell) {
                var inner = document.createElement('div');
                inner.className = 'keep-together';
                while (cell.firstChild) inner.appendChild(cell.firstChild);
                cell.appendChild(inner);
            });
            return count;
        })()
        """

    private func keepHeadingsWithNextBlock(_ webView: WKWebView) {
        webView.evaluateJavaScript(Self.keepTogetherScript) { [weak self] _, _ in
            guard let self, self.completion != nil else { return }
            self.print(webView)
        }
    }

    private func print(_ webView: WKWebView) {
        guard let options else { return }
        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent("markraw-export-\(UUID().uuidString).pdf")
        outputURL = output

        // Paper size and margins come from the print info: WebKit ignores
        // `@page { size }`.
        let info = NSPrintInfo()
        info.paperSize = options.paperSize.size
        info.orientation = .portrait
        let margin = options.margins.points
        info.topMargin = margin
        info.bottomMargin = margin
        info.leftMargin = margin
        info.rightMargin = margin
        info.isHorizontallyCentered = false
        info.isVerticallyCentered = false
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.scalingFactor = 1
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = output

        let operation = webView.printOperation(with: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        operation.view?.frame = NSRect(origin: .zero, size: info.paperSize)

        // WebKit prints asynchronously from its web process, so the
        // synchronous `run()` never returns; the operation has to be modal for
        // a window. This one stays hidden.
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                              styleMask: [.borderless], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        hostWindow = window
        operation.runModal(for: window, delegate: self,
                           didRun: #selector(printOperationDidRun(_:success:contextInfo:)),
                           contextInfo: nil)
    }

    @objc private func printOperationDidRun(_ operation: NSPrintOperation, success: Bool, contextInfo: UnsafeMutableRawPointer?) {
        guard let outputURL, let options else { return }
        defer { try? FileManager.default.removeItem(at: outputURL) }
        guard success, let data = try? Data(contentsOf: outputURL) else {
            finish(.failure(CocoaError(.fileWriteUnknown)))
            return
        }
        if options.pageNumbers {
            finish(.success(PDFPageNumbers.adding(to: data, bottomMargin: options.margins.points) ?? data))
        } else {
            finish(.success(data))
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
        hostWindow = nil
        outputURL = nil
        callback?(result)
        selfRef = nil
    }
}

/// Draws "page / total" in the bottom margin of every page of a PDF. WebKit's
/// print layout has no page numbers of its own (CSS margin boxes and the print
/// info's header-and-footer flag draw nothing), so each page is redrawn into a
/// new PDF with the number added, and the link annotations, which redrawing
/// drops, are copied over.
enum PDFPageNumbers {
    static func adding(to data: Data, bottomMargin: Double) -> Data? {
        guard let source = PDFDocument(data: data), source.pageCount > 0 else { return nil }
        let output = NSMutableData()
        guard let consumer = CGDataConsumer(data: output as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else { return nil }

        let total = source.pageCount
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9),
            .foregroundColor: NSColor(white: 0.45, alpha: 1)
        ]
        for index in 0..<total {
            guard let page = source.page(at: index), let pageRef = page.pageRef else { return nil }
            var box = page.bounds(for: .mediaBox)
            context.beginPage(mediaBox: &box)
            context.drawPDFPage(pageRef)
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(string: "\(index + 1) / \(total)", attributes: attributes))
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            context.textPosition = CGPoint(x: box.minX + (box.width - CGFloat(width)) / 2,
                                           y: box.minY + CGFloat(bottomMargin) / 2 - 3)
            CTLineDraw(line, context)
            context.endPage()
        }
        context.closePDF()

        guard let numbered = PDFDocument(data: output as Data) else { return nil }
        for index in 0..<total {
            guard let from = source.page(at: index), let to = numbered.page(at: index) else { continue }
            for annotation in from.annotations where annotation.type == "Link" {
                let copy = PDFAnnotation(bounds: annotation.bounds, forType: .link, withProperties: nil)
                if let url = annotation.url {
                    copy.url = url
                } else if let destination = annotation.destination, let target = destination.page,
                          let targetPage = numbered.page(at: source.index(for: target)) {
                    copy.destination = PDFDestination(page: targetPage, at: destination.point)
                } else {
                    continue
                }
                let border = PDFBorder()
                border.lineWidth = 0
                copy.border = border
                to.addAnnotation(copy)
            }
        }
        return numbered.dataRepresentation()
    }
}
