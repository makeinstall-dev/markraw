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
}
