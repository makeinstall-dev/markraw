// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class AppStateTests: XCTestCase {

    // MARK: - Helpers

    private func makeItem(path: String, relativePath: String) -> MarkdownFileItem {
        let url = URL(fileURLWithPath: path)
        return MarkdownFileItem(url: url, relativePath: relativePath)
    }

    private func makeItem(path: String, relativePath: String, modificationDate: Date) -> MarkdownFileItem {
        let url = URL(fileURLWithPath: path)
        return MarkdownFileItem(url: url, relativePath: relativePath, modificationDate: modificationDate)
    }

    // MARK: - Folder with README.md

    func testPreferredInitialFilePicksREADME() {
        let files = [
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
            makeItem(path: "/folder/README.md", relativePath: "README.md"),
            makeItem(path: "/folder/zebra.md", relativePath: "zebra.md"),
        ]
        let result = AppState.preferredInitialFile(from: files, sortOrder: .nameAscending)
        XCTAssertEqual(result?.url.lastPathComponent, "README.md")
    }

    func testPreferredInitialFilePicksReadmeCaseInsensitive() {
        let files = [
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
            makeItem(path: "/folder/readme.md", relativePath: "readme.md"),
        ]
        let result = AppState.preferredInitialFile(from: files, sortOrder: .nameAscending)
        XCTAssertEqual(result?.url.lastPathComponent, "readme.md")
    }

    // MARK: - Folder without README

    func testPreferredInitialFilePicksFirstRootFile() {
        let files = [
            makeItem(path: "/folder/beta.md", relativePath: "beta.md"),
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
        ]
        // With ascending name order, alpha wins regardless of array order.
        let result = AppState.preferredInitialFile(from: files, sortOrder: .nameAscending)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.url.lastPathComponent, "alpha.md")
    }

    func testPreferredInitialFileHonorsNameDescending() {
        let files = [
            makeItem(path: "/folder/beta.md", relativePath: "beta.md"),
            makeItem(path: "/folder/alpha.md", relativePath: "alpha.md"),
        ]
        let result = AppState.preferredInitialFile(from: files, sortOrder: .nameDescending)
        XCTAssertEqual(result?.url.lastPathComponent, "beta.md")
    }

    func testPreferredInitialFileHonorsDateNewest() {
        let older = makeItem(path: "/folder/old.md", relativePath: "old.md",
                             modificationDate: Date(timeIntervalSince1970: 1_000_000))
        let newer = makeItem(path: "/folder/new.md", relativePath: "new.md",
                             modificationDate: Date(timeIntervalSince1970: 2_000_000))
        let result = AppState.preferredInitialFile(from: [older, newer], sortOrder: .dateNewest)
        XCTAssertEqual(result?.url.lastPathComponent, "new.md")
    }

    func testPreferredInitialFileHonorsDateOldest() {
        let older = makeItem(path: "/folder/old.md", relativePath: "old.md",
                             modificationDate: Date(timeIntervalSince1970: 1_000_000))
        let newer = makeItem(path: "/folder/new.md", relativePath: "new.md",
                             modificationDate: Date(timeIntervalSince1970: 2_000_000))
        let result = AppState.preferredInitialFile(from: [older, newer], sortOrder: .dateOldest)
        XCTAssertEqual(result?.url.lastPathComponent, "old.md")
    }

    func testPreferredInitialFileREADMEAlwaysWins() {
        // Even with a sort that wouldn't put README first, the README wins.
        let oldReadme = makeItem(path: "/folder/README.md", relativePath: "README.md",
                                 modificationDate: Date(timeIntervalSince1970: 1_000_000))
        let newZebra = makeItem(path: "/folder/zebra.md", relativePath: "zebra.md",
                                modificationDate: Date(timeIntervalSince1970: 2_000_000))
        let result = AppState.preferredInitialFile(from: [oldReadme, newZebra], sortOrder: .dateNewest)
        XCTAssertEqual(result?.url.lastPathComponent, "README.md")
    }

    // MARK: - Empty folder

    func testPreferredInitialFileEmptyFolder() {
        let result = AppState.preferredInitialFile(from: [], sortOrder: .nameAscending)
        XCTAssertNil(result)
    }

    // MARK: - README in subdirectory only

    func testPreferredInitialFileREADMEInSubdirectoryOnly() {
        let files = [
            makeItem(path: "/folder/docs/README.md", relativePath: "docs/README.md"),
            makeItem(path: "/folder/guide.md", relativePath: "guide.md"),
        ]
        // Should pick root file (guide.md) over subdirectory README
        let result = AppState.preferredInitialFile(from: files, sortOrder: .nameAscending)
        XCTAssertEqual(result?.url.lastPathComponent, "guide.md")
    }

    func testPreferredInitialFileFallsBackToFirstFileOverall() {
        let files = [
            makeItem(path: "/folder/sub/deep.md", relativePath: "sub/deep.md"),
        ]
        // No root files, should fall back to first file overall
        let result = AppState.preferredInitialFile(from: files, sortOrder: .nameAscending)
        XCTAssertEqual(result?.url.lastPathComponent, "deep.md")
    }

    func testPreferredInitialFileFallbackHonorsDateSort() {
        let older = makeItem(path: "/folder/sub/old.md", relativePath: "sub/old.md",
                             modificationDate: Date(timeIntervalSince1970: 1_000_000))
        let newer = makeItem(path: "/folder/sub/new.md", relativePath: "sub/new.md",
                             modificationDate: Date(timeIntervalSince1970: 2_000_000))
        // No root files; with date-newest sort, the newer nested file wins.
        let result = AppState.preferredInitialFile(from: [older, newer], sortOrder: .dateNewest)
        XCTAssertEqual(result?.url.lastPathComponent, "new.md")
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
