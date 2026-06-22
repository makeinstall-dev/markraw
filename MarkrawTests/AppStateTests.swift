// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class AppStateTests: XCTestCase {

    // MARK: - Helpers

    private func makeItem(path: String, relativePath: String) -> MarkdownFileItem {
        let url = URL(fileURLWithPath: path)
        return MarkdownFileItem(url: url, relativePath: relativePath)
    }

    // MARK: - Folder with README.md

    func testPreferredInitialFilePicksREADME() {
        let files = [
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
            makeItem(path: "/folder/README.md", relativePath: "README.md"),
            makeItem(path: "/folder/zebra.md", relativePath: "zebra.md"),
        ]
        let result = AppState.preferredInitialFile(from: files)
        XCTAssertEqual(result?.url.lastPathComponent, "README.md")
    }

    func testPreferredInitialFilePicksReadmeCaseInsensitive() {
        let files = [
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
            makeItem(path: "/folder/readme.md", relativePath: "readme.md"),
        ]
        let result = AppState.preferredInitialFile(from: files)
        XCTAssertEqual(result?.url.lastPathComponent, "readme.md")
    }

    // MARK: - Folder without README

    func testPreferredInitialFilePicksFirstRootFile() {
        let files = [
            makeItem(path: "/folder/beta.md", relativePath: "beta.md"),
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
        ]
        // Files array order matters - it picks the first root file in array order
        let result = AppState.preferredInitialFile(from: files)
        XCTAssertNotNil(result)
        // Should pick the first root-level file in the array
        XCTAssertEqual(result?.url.lastPathComponent, "beta.md")
    }

    // MARK: - Empty folder

    func testPreferredInitialFileEmptyFolder() {
        let result = AppState.preferredInitialFile(from: [])
        XCTAssertNil(result)
    }

    // MARK: - README in subdirectory only

    func testPreferredInitialFileREADMEInSubdirectoryOnly() {
        let files = [
            makeItem(path: "/folder/docs/README.md", relativePath: "docs/README.md"),
            makeItem(path: "/folder/guide.md", relativePath: "guide.md"),
        ]
        // Should pick root file (guide.md) over subdirectory README
        let result = AppState.preferredInitialFile(from: files)
        XCTAssertEqual(result?.url.lastPathComponent, "guide.md")
    }

    func testPreferredInitialFileFallsBackToFirstFileOverall() {
        let files = [
            makeItem(path: "/folder/sub/deep.md", relativePath: "sub/deep.md"),
        ]
        // No root files, should fall back to first file overall
        let result = AppState.preferredInitialFile(from: files)
        XCTAssertEqual(result?.url.lastPathComponent, "deep.md")
    }

    // MARK: - Resolving local markdown links

    func testResolveLinkedFileURLSiblingFile() {
        let current = URL(fileURLWithPath: "/docs/index.md")
        let resolved = AppState.resolveLinkedFileURL(target: "other.md", relativeTo: current)
        XCTAssertEqual(resolved.path, "/docs/other.md")
    }

    func testResolveLinkedFileURLSubdirectory() {
        // Regression: a link into a subdirectory must keep the subdirectory,
        // not collapse to just the filename.
        let current = URL(fileURLWithPath: "/project/README.md")
        let resolved = AppState.resolveLinkedFileURL(target: "docs/setup.md", relativeTo: current)
        XCTAssertEqual(resolved.path, "/project/docs/setup.md")
    }

    func testResolveLinkedFileURLParentReference() {
        let current = URL(fileURLWithPath: "/project/docs/setup.md")
        let resolved = AppState.resolveLinkedFileURL(target: "../README.md", relativeTo: current)
        XCTAssertEqual(resolved.path, "/project/README.md")
    }

    func testResolveLinkedFileURLAbsolutePath() {
        // WebKit may hand us an already-resolved absolute path.
        let current = URL(fileURLWithPath: "/project/README.md")
        let resolved = AppState.resolveLinkedFileURL(target: "/other/notes/foo.md", relativeTo: current)
        XCTAssertEqual(resolved.path, "/other/notes/foo.md")
    }

    func testResolveLinkedFileURLNestedThenParent() {
        let current = URL(fileURLWithPath: "/project/a/b/page.md")
        let resolved = AppState.resolveLinkedFileURL(target: "../../c/target.md", relativeTo: current)
        XCTAssertEqual(resolved.path, "/project/c/target.md")
    }
}
