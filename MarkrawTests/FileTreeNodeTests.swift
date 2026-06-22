// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FileTreeNodeTests: XCTestCase {

    // MARK: - Helpers

    private func makeItem(path: String) -> MarkdownFileItem {
        let url = URL(fileURLWithPath: "/test/\(path)")
        return MarkdownFileItem(url: url, relativePath: path)
    }

    // MARK: - Flat files only

    func testFlatFilesOnly() {
        let files = [
            makeItem(path: "beta.md"),
            makeItem(path: "alpha.md"),
        ]
        let tree = FileTreeNode.buildTree(from: files)

        // Should be sorted alphabetically
        XCTAssertEqual(tree.count, 2)
        XCTAssertEqual(tree[0].name, "alpha.md")
        XCTAssertEqual(tree[1].name, "beta.md")
        XCTAssertFalse(tree[0].isDirectory)
        XCTAssertFalse(tree[1].isDirectory)
    }

    // MARK: - Nested directories

    func testNestedDirectories() {
        let files = [
            makeItem(path: "root.md"),
            makeItem(path: "docs/guide.md"),
            makeItem(path: "docs/api.md"),
        ]
        let tree = FileTreeNode.buildTree(from: files)

        // Should have 1 directory + 1 root file
        let dirs = tree.filter { $0.isDirectory }
        let rootFiles = tree.filter { !$0.isDirectory }
        XCTAssertEqual(dirs.count, 1)
        XCTAssertEqual(dirs[0].name, "docs")
        XCTAssertEqual(dirs[0].children?.count, 2)
        XCTAssertEqual(rootFiles.count, 1)
        XCTAssertEqual(rootFiles[0].name, "root.md")
    }

    // MARK: - Deeply nested

    func testDeeplyNested() {
        let files = [
            makeItem(path: "a/b/c.md"),
        ]
        let tree = FileTreeNode.buildTree(from: files)

        XCTAssertEqual(tree.count, 1)
        XCTAssertTrue(tree[0].isDirectory)
        XCTAssertEqual(tree[0].name, "a")

        let bLevel = tree[0].children!
        XCTAssertEqual(bLevel.count, 1)
        XCTAssertTrue(bLevel[0].isDirectory)
        XCTAssertEqual(bLevel[0].name, "b")

        let cLevel = bLevel[0].children!
        XCTAssertEqual(cLevel.count, 1)
        XCTAssertFalse(cLevel[0].isDirectory)
        XCTAssertEqual(cLevel[0].name, "c.md")
    }

    // MARK: - Single file

    func testSingleFile() {
        let files = [makeItem(path: "README.md")]
        let tree = FileTreeNode.buildTree(from: files)

        XCTAssertEqual(tree.count, 1)
        XCTAssertEqual(tree[0].name, "README.md")
        XCTAssertFalse(tree[0].isDirectory)
    }

    // MARK: - Empty array

    func testEmptyArray() {
        let tree = FileTreeNode.buildTree(from: [])
        XCTAssertTrue(tree.isEmpty)
    }

    // MARK: - File count

    func testFileCountForDirectory() {
        let files = [
            makeItem(path: "docs/a.md"),
            makeItem(path: "docs/b.md"),
            makeItem(path: "docs/sub/c.md"),
        ]
        let tree = FileTreeNode.buildTree(from: files)
        let docsNode = tree.first { $0.name == "docs" }!
        XCTAssertEqual(docsNode.fileCount, 3)
    }
}
