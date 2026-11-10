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
///
/// A second host, `markraw-preview://assets/<name>`, serves the bundled
/// third-party libraries (Mermaid, KaTeX and its fonts) that pages load lazily
/// — only when a document actually contains a diagram or math — instead of
/// inlining ~3 MB into every page. It serves a fixed allowlist out of the
/// app bundle and nothing else; the page CSP allows scripts from this host
/// only, so a document can't load scripts from the user's folders.
@MainActor
final class PreviewSchemeHandler: NSObject, WKURLSchemeHandler {
    nonisolated static let scheme = "markraw-preview"
    nonisolated static let host = "local"
    nonisolated static let assetsHost = "assets"

    /// Bundled vendor files the assets host may serve, relative to
    /// `Resources/vendor`. KaTeX fonts are matched by `isAllowedAsset`.
    nonisolated static let assetAllowlist: Set<String> = [
        "mermaid.min.js",
        "katex/katex.min.js",
        "katex/katex.min.css",
    ]

    /// The bundled vendor directory the assets host serves from.
    nonisolated static let bundledAssetsRoot: URL? = Bundle.main.resourceURL?.appendingPathComponent("vendor")

    /// What a request resolves to. Pure so the access rules are unit-testable.
    enum Resolution: Equatable {
        case page
        case file(URL)
        /// A bundled library file, served from the assets host.
        case asset(URL)
        case denied
    }

    private var pageHTML = ""
    private var pagePath = ""
    private var readableRoot: URL?
    private let assetsRoot: URL?
    /// Tasks WebKit hasn't stopped yet. Responding to a stopped task raises an
    /// Objective-C exception, so async file reads check membership first.
    private var activeTasks: Set<ObjectIdentifier> = []

    init(assetsRoot: URL? = PreviewSchemeHandler.bundledAssetsRoot) {
        self.assetsRoot = assetsRoot
        super.init()
    }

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

    /// Routes a request by host: `local` → the page / readable-root files,
    /// `assets` → the bundled-library allowlist, anything else → denied.
    static func resolve(host: String?, requestPath: String, pagePath: String,
                        readableRoot: URL?, assetsRoot: URL?) -> Resolution {
        switch host?.lowercased() {
        case Self.host:
            return resolve(requestPath: requestPath, pagePath: pagePath, readableRoot: readableRoot)
        case assetsHost:
            return resolveAsset(requestPath: requestPath, assetsRoot: assetsRoot)
        default:
            return .denied
        }
    }

    /// An allowlisted vendor file under `assetsRoot`, else `.denied`. The
    /// name is matched verbatim (before any path normalization), so `..`,
    /// `//` or `./` spellings never match.
    static func resolveAsset(requestPath: String, assetsRoot: URL?) -> Resolution {
        guard let assetsRoot, requestPath.hasPrefix("/") else { return .denied }
        let name = String(requestPath.dropFirst())
        guard isAllowedAsset(name) else { return .denied }
        return .asset(assetsRoot.appendingPathComponent(name))
    }

    nonisolated static func isAllowedAsset(_ name: String) -> Bool {
        if assetAllowlist.contains(name) { return true }
        return name.range(of: #"^katex/fonts/KaTeX_[A-Za-z0-9-]+\.woff2$"#, options: .regularExpression) != nil
    }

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
        switch Self.resolve(host: url.host, requestPath: url.path, pagePath: pagePath,
                            readableRoot: readableRoot, assetsRoot: assetsRoot) {
        case .page:
            respond(to: urlSchemeTask, url: url, data: Data(pageHTML.utf8), mimeType: "text/html; charset=utf-8")
        case .denied:
            urlSchemeTask.didFailWithError(URLError(.noPermissionsToReadFile))
        case .file(let fileURL):
            serveFromDisk(fileURL, to: urlSchemeTask, url: url, allowCrossOrigin: false)
        case .asset(let fileURL):
            serveFromDisk(fileURL, to: urlSchemeTask, url: url,
                          allowCrossOrigin: Self.allowsCrossOrigin(.asset(fileURL)))
        }
    }

    /// Read off the main thread — images (and mermaid.min.js) can be large.
    private func serveFromDisk(_ fileURL: URL, to urlSchemeTask: any WKURLSchemeTask, url: URL, allowCrossOrigin: Bool) {
        let id = ObjectIdentifier(urlSchemeTask)
        activeTasks.insert(id)
        Task.detached(priority: .userInitiated) {
            let data = try? Data(contentsOf: fileURL)
            await MainActor.run {
                guard self.activeTasks.remove(id) != nil else { return } // stopped meanwhile
                if let data {
                    self.respond(to: urlSchemeTask, url: url, data: data,
                                 mimeType: Self.mimeType(for: fileURL), allowCrossOrigin: allowCrossOrigin)
                } else {
                    urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
                }
            }
        }
    }

    /// Whether a response gets `Access-Control-Allow-Origin: *`. Only the
    /// bundled KaTeX fonts need it: the page (local host) loads them cross-
    /// origin via @font-face, which requires CORS. Scripts and stylesheets
    /// load cross-origin without it, and user files never get it.
    nonisolated static func allowsCrossOrigin(_ resolution: Resolution) -> Bool {
        guard case .asset(let url) = resolution else { return false }
        return url.pathExtension.lowercased() == "woff2"
    }

    nonisolated static func mimeType(for fileURL: URL) -> String {
        switch fileURL.pathExtension.lowercased() {
        case "js": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "woff2": return "font/woff2"
        default:
            return UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType
                ?? "application/octet-stream"
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
        activeTasks.remove(ObjectIdentifier(urlSchemeTask))
    }

    private func respond(to task: any WKURLSchemeTask, url: URL, data: Data, mimeType: String,
                         allowCrossOrigin: Bool = false) {
        // no-store: the page URL stays the same across reloads (theme change,
        // reopen) while its content changes, so nothing may be cached.
        var headers = ["Content-Type": mimeType,
                       "Content-Length": "\(data.count)",
                       "Cache-Control": "no-store"]
        // The page (local host) loads KaTeX fonts cross-origin from the assets
        // host, and @font-face fetches require CORS. Bundled, public files only.
        if allowCrossOrigin { headers["Access-Control-Allow-Origin"] = "*" }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: headers)!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }
}
