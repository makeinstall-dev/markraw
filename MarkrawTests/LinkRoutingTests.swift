// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class LinkRoutingTests: XCTestCase {

    private func makeCoordinator(onLocalMd: @escaping (String) -> Void) -> MarkdownWebView.Coordinator {
        let view = MarkdownWebView(
            markdown: "",
            themeColors: MarkdownTheme.githubLight.colors,
            searchQuery: "",
            currentFileURL: nil,
            onLocalMdLink: onLocalMd
        )
        return view.makeCoordinator()
    }

    // A local .md link routes to the in-app open callback with its absolute path.
    func testRoutesLocalMarkdownToApp() {
        let exp = expectation(description: "onLocalMdLink called")
        var received: String?
        let coordinator = makeCoordinator { path in
            received = path
            exp.fulfill()
        }

        let handled = coordinator.routeLinkClick(URL(fileURLWithPath: "/docs/guide.md"))

        XCTAssertTrue(handled)
        wait(for: [exp], timeout: 1.0)
        XCTAssertEqual(received, "/docs/guide.md")
    }

    // A local markdown link in a subdirectory keeps its full path.
    func testRoutesSubdirectoryMarkdown() {
        let exp = expectation(description: "onLocalMdLink called")
        var received: String?
        let coordinator = makeCoordinator { path in
            received = path
            exp.fulfill()
        }

        _ = coordinator.routeLinkClick(URL(fileURLWithPath: "/project/sub/NESTED.md"))

        wait(for: [exp], timeout: 1.0)
        XCTAssertEqual(received, "/project/sub/NESTED.md")
    }

    // Relative links resolve against the page's markraw-preview: URL; they
    // must route like the file they stand for.
    func testRoutesPreviewSchemeMarkdownToApp() {
        let exp = expectation(description: "onLocalMdLink called")
        var received: String?
        let coordinator = makeCoordinator { path in
            received = path
            exp.fulfill()
        }

        let handled = coordinator.routeLinkClick(PreviewSchemeHandler.url(forPath: "/docs/sub/../other.md"))

        XCTAssertTrue(handled)
        wait(for: [exp], timeout: 1.0)
        XCTAssertEqual(received, "/docs/other.md")
    }

    // Unknown schemes (javascript:, data:, …) are ignored, not opened.
    func testIgnoresUnknownScheme() {
        var called = false
        let coordinator = makeCoordinator { _ in called = true }

        let handled = coordinator.routeLinkClick(URL(string: "javascript:alert(1)")!)

        XCTAssertFalse(handled, "Unknown schemes must not be treated as handled")
        XCTAssertFalse(called, "Unknown schemes must not trigger an in-app open")
    }

    // NOTE: web/mailto/tel and non-md local files are intentionally not unit
    // tested here because routeLinkClick hands them to NSWorkspace.open, which
    // would launch external apps during the test run.
}
