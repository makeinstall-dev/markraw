// SPDX-License-Identifier: GPL-3.0-or-later

import Cocoa
import Quartz
import WebKit

class PreviewViewController: NSViewController, QLPreviewingController {

    private var webView: WKWebView!

    override func loadView() {
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        self.view = webView
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        do {
            let markdown = try String(contentsOf: url, encoding: .utf8)
            let html = QuickLookHTML.page(markdown: markdown)
            webView.loadHTMLString(html, baseURL: Bundle.main.resourceURL)
            handler(nil)
        } catch {
            handler(error)
        }
    }
}
