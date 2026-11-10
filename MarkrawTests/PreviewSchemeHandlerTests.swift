// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class PreviewSchemeHandlerTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("PreviewSchemeHandlerTests-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: root.appendingPathComponent("docs/img"),
                                                withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var docs: URL { root.appendingPathComponent("docs") }
    private var page: String { docs.appendingPathComponent("README.md").path }

    private func resolve(_ path: String, readableRoot: URL?) -> PreviewSchemeHandler.Resolution {
        PreviewSchemeHandler.resolve(requestPath: path, pagePath: page, readableRoot: readableRoot)
    }

    // The page's own path serves the in-memory HTML, never the file on disk.
    func testPagePathServesPage() {
        XCTAssertEqual(resolve(page, readableRoot: docs), .page)
        XCTAssertEqual(resolve(page, readableRoot: nil), .page)
    }

    // Files inside the document's folder (and its subfolders) are readable.
    func testFileInsideRootIsServed() {
        let image = docs.appendingPathComponent("img/a.png").path
        XCTAssertEqual(resolve(image, readableRoot: docs), .file(URL(fileURLWithPath: image)))
    }

    // `..` can't climb out of the folder.
    func testParentTraversalIsDenied() {
        XCTAssertEqual(resolve(docs.path + "/../secret.txt", readableRoot: docs), .denied)
        XCTAssertEqual(resolve("/etc/passwd", readableRoot: docs), .denied)
    }

    // A sibling whose name shares the root's prefix is not inside the root.
    func testPrefixSiblingIsDenied() {
        XCTAssertEqual(resolve(root.path + "/docs-private/key.pem", readableRoot: docs), .denied)
    }

    // A symlink inside the folder pointing outside it doesn't widen access.
    func testSymlinkEscapeIsDenied() throws {
        try FileManager.default.createSymbolicLink(at: docs.appendingPathComponent("escape"),
                                                   withDestinationURL: URL(fileURLWithPath: "/etc"))
        XCTAssertEqual(resolve(docs.path + "/escape/hosts", readableRoot: docs), .denied)
    }

    // With no readable root (no document folder), only the page is served.
    func testNoRootDeniesFiles() {
        XCTAssertEqual(resolve(docs.appendingPathComponent("img/a.png").path, readableRoot: nil), .denied)
    }

    // Paths round-trip through the scheme, including spaces and non-ASCII.
    func testURLRoundTrip() {
        let path = "/Users/me/My Notes/café.md"
        let url = PreviewSchemeHandler.url(forPath: path)
        XCTAssertEqual(url.scheme, PreviewSchemeHandler.scheme)
        XCTAssertEqual(PreviewSchemeHandler.fileURL(for: url)?.path, path)
    }

    func testFileURLIgnoresOtherSchemes() {
        XCTAssertNil(PreviewSchemeHandler.fileURL(for: URL(string: "https://example.com/a.md")!))
        XCTAssertNil(PreviewSchemeHandler.fileURL(for: URL(fileURLWithPath: "/a.md")))
    }

    // serve() returns the page URL and normalizes the page path.
    func testServeReturnsPageURL() {
        let handler = PreviewSchemeHandler()
        let url = handler.serve(html: "<p>x</p>", pagePath: "/docs/./README.md", readableRoot: nil)
        XCTAssertEqual(url, PreviewSchemeHandler.url(forPath: "/docs/README.md"))
    }

    // MARK: Assets host

    private var assets: URL { root.appendingPathComponent("vendor") }

    private func resolve(host: String?, _ path: String) -> PreviewSchemeHandler.Resolution {
        PreviewSchemeHandler.resolve(host: host, requestPath: path, pagePath: page,
                                     readableRoot: docs, assetsRoot: assets)
    }

    // Allowlisted bundled libraries (and KaTeX's woff2 fonts) are served.
    func testAssetsHostServesAllowlistedFiles() {
        for name in ["mermaid.min.js", "katex/katex.min.js", "katex/katex.min.css",
                     "katex/fonts/KaTeX_Main-Regular.woff2", "katex/fonts/KaTeX_AMS-Regular.woff2"] {
            XCTAssertEqual(resolve(host: "assets", "/" + name), .asset(assets.appendingPathComponent(name)), name)
        }
        // Host matching is case-insensitive, like URL hosts.
        XCTAssertEqual(resolve(host: "ASSETS", "/mermaid.min.js"), .asset(assets.appendingPathComponent("mermaid.min.js")))
    }

    // Anything not on the allowlist is denied, including traversal tricks and
    // other files that do exist in the vendor folder.
    func testAssetsHostDeniesUnknownAndTraversal() {
        for path in ["/VERSIONS", "/LICENSES", "/evil.js", "/katex/fonts/KaTeX_Main-Regular.ttf",
                     "/katex/fonts/../../../../etc/passwd", "/../Info.plist", "/./mermaid.min.js",
                     "//mermaid.min.js", "/katex/../mermaid.min.js", "/katex/fonts/x/KaTeX_Main.woff2",
                     "/" + docs.appendingPathComponent("README.md").path, "mermaid.min.js", "/", ""] {
            XCTAssertEqual(resolve(host: "assets", path), .denied, path)
        }
    }

    // The assets host never serves the page or the user's files, and the
    // local host never serves bundle files outside the readable root.
    func testHostsDoNotCrossOver() {
        XCTAssertEqual(resolve(host: "assets", page), .denied)
        let bundled = assets.appendingPathComponent("mermaid.min.js").path
        XCTAssertEqual(resolve(host: "local", bundled), .denied)
        XCTAssertEqual(resolve(host: "local", Bundle.main.bundlePath + "/Contents/Resources/vendor/mermaid.min.js"), .denied)
        XCTAssertEqual(resolve(host: "local", page), .page)
    }

    func testOnlyFontsGetCORS() {
        XCTAssertTrue(PreviewSchemeHandler.allowsCrossOrigin(.asset(assets.appendingPathComponent("katex/fonts/KaTeX_Main-Regular.woff2"))))
        XCTAssertFalse(PreviewSchemeHandler.allowsCrossOrigin(.asset(assets.appendingPathComponent("mermaid.min.js"))))
        XCTAssertFalse(PreviewSchemeHandler.allowsCrossOrigin(.asset(assets.appendingPathComponent("katex/katex.min.css"))))
        XCTAssertFalse(PreviewSchemeHandler.allowsCrossOrigin(.file(docs.appendingPathComponent("font.woff2"))))
        XCTAssertFalse(PreviewSchemeHandler.allowsCrossOrigin(.page))
    }

    func testUnknownHostIsDenied() {
        XCTAssertEqual(resolve(host: "evil", "/mermaid.min.js"), .denied)
        XCTAssertEqual(resolve(host: nil, page), .denied)
    }

    func testNoAssetsRootDeniesAssets() {
        XCTAssertEqual(PreviewSchemeHandler.resolve(host: "assets", requestPath: "/mermaid.min.js", pagePath: page,
                                                    readableRoot: docs, assetsRoot: nil), .denied)
    }

    // The bundled files the allowlist names actually ship in the app.
    func testAllowlistedAssetsAreBundled() throws {
        let root = try XCTUnwrap(PreviewSchemeHandler.bundledAssetsRoot)
        for name in PreviewSchemeHandler.assetAllowlist {
            XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path), name)
        }
        let fonts = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("katex/fonts").path)
        XCTAssertFalse(fonts.isEmpty)
        for font in fonts { XCTAssertTrue(PreviewSchemeHandler.isAllowedAsset("katex/fonts/" + font), font) }
    }
}
