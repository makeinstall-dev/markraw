// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import UniformTypeIdentifiers
import WebKit

/// Serves the rendered-markdown page and its local images to a `WKWebView`
/// through a custom URL scheme, so nothing is ever written to disk.
///
/// Previously the page was written as a hidden `.markraw-*.html` file next to
/// the markdown document and loaded with `loadFileURL(_:allowingReadAccessTo:)`
/// — the only way to let a file-backed page read sibling images without
/// granting the whole disk. That left files in the user's folders (visible to
/// git, sync tools, and left behind on a crash) and failed in read-only
/// folders. Here the page is served from memory instead.
///
/// URLs mirror the file system: the page for `/docs/README.md` lives at
/// `markraw-preview://local/docs/README.md`, so relative image and link
/// references resolve exactly as they would against a `file:` URL. Requests
/// other than the page itself are served from disk only when they fall inside
/// `readableRoot` — the open workspace folder containing the document (see
/// `AppState.previewReadableRoot`), or the document's own folder.
@MainActor
final class PreviewSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "markraw-preview"
    static let host = "local"

    /// What a request resolves to. Pure so the access rules are unit-testable.
    enum Resolution: Equatable {
        case page
        case file(URL)
        case denied
    }

    private var pageHTML = ""
    private var pagePath = ""
    private var readableRoot: URL?
    /// Tasks WebKit hasn't stopped yet. Responding to a stopped task raises an
    /// Objective-C exception, so async file reads check membership first.
    private var activeTasks: Set<ObjectIdentifier> = []

    /// Set the page to serve and return the URL to load it from.
    /// - Parameters:
    ///   - pagePath: absolute file-system path the page pretends to live at
    ///     (the markdown file itself), which relative URLs resolve against.
    ///   - readableRoot: directory whose contents the page may load; `nil`
    ///     allows nothing but the page.
    func serve(html: String, pagePath: String, readableRoot: URL?) -> URL {
        self.pageHTML = html
        self.pagePath = (pagePath as NSString).standardizingPath
        self.readableRoot = readableRoot
        return Self.url(forPath: self.pagePath)
    }

    // MARK: URL mapping

    /// The scheme URL for an absolute file-system path.
    static func url(forPath path: String) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = path
        return components.url ?? URL(string: "\(scheme)://\(host)/")!
    }

    /// The `file:` URL a scheme URL stands for (e.g. a clicked relative link),
    /// or `nil` if it isn't one of ours.
    static func fileURL(for url: URL) -> URL? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        return URL(fileURLWithPath: url.path).standardizedFileURL
    }

    // MARK: Access rules

    static func resolve(requestPath: String, pagePath: String, readableRoot: URL?) -> Resolution {
        let requested = (requestPath as NSString).standardizingPath
        if requested == (pagePath as NSString).standardizingPath { return .page }
        guard let readableRoot else { return .denied }

        // Resolve symlinks on both sides so a link inside the folder can't be
        // used to read outside it, and compare whole path components so
        // `/docs-private` doesn't pass for a `/docs` root.
        let root = readableRoot.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        let target = URL(fileURLWithPath: requested).standardizedFileURL.resolvingSymlinksInPath()
        guard target.pathComponents.count > root.count,
              Array(target.pathComponents.prefix(root.count)) == root else { return .denied }
        return .file(target)
    }

    // MARK: WKURLSchemeHandler

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        switch Self.resolve(requestPath: url.path, pagePath: pagePath, readableRoot: readableRoot) {
        case .page:
            respond(to: urlSchemeTask, url: url, data: Data(pageHTML.utf8), mimeType: "text/html; charset=utf-8")
        case .denied:
            urlSchemeTask.didFailWithError(URLError(.noPermissionsToReadFile))
        case .file(let fileURL):
            // Read off the main thread — images can be large.
            let id = ObjectIdentifier(urlSchemeTask)
            activeTasks.insert(id)
            Task.detached(priority: .userInitiated) {
                let data = try? Data(contentsOf: fileURL)
                await MainActor.run {
                    guard self.activeTasks.remove(id) != nil else { return } // stopped meanwhile
                    if let data {
                        let mime = UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType
                            ?? "application/octet-stream"
                        self.respond(to: urlSchemeTask, url: url, data: data, mimeType: mime)
                    } else {
                        urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
                    }
                }
            }
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
        activeTasks.remove(ObjectIdentifier(urlSchemeTask))
    }

    private func respond(to task: any WKURLSchemeTask, url: URL, data: Data, mimeType: String) {
        // no-store: the page URL stays the same across reloads (theme change,
        // reopen) while its content changes, so nothing may be cached.
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": mimeType,
                                                      "Content-Length": "\(data.count)",
                                                      "Cache-Control": "no-store"])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }
}
