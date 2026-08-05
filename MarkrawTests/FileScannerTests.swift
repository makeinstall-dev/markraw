// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FileScannerTests: XCTestCase {

    private var tempRoot: URL!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("FileScannerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        // Resolve symlinks (/var -> /private/var) so relativePath computation
        // matches the paths the directory enumerator returns.
        tempRoot = base.resolvingSymlinksInPath()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempRoot)
    }

    private func write(_ relativePath: String, _ contents: String = "x") throws {
        let url = tempRoot.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try contents.write(to: url, atomically: true, encoding: .utf8)
    }

    private func defaultExclusions() -> Set<String> {
        Set(AppState.defaultExcludedFolders
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty })
    }

    // Regression: a `.DS_Store` file (which is in the excluded set) sitting next
    // to a sibling subdirectory must not cause that subdirectory's contents to
    // be skipped. Previously skipDescendants() was called for matched *files*,
    // corrupting the enumerator and dropping a sibling folder entirely.
    func testExcludedFileDoesNotSkipSiblingDirectory() throws {
        // Create .DS_Store first so it tends to enumerate before the dirs.
        try write(".DS_Store")
        try write("plugin-a/README.md")
        try write("plugin-a/skills/skill/SKILL.md")
        try write("plugin-b/README.md")
        try write("top.md")

        let files = FileScanner.scanFiles(in: tempRoot, excludedFolders: defaultExclusions())
        // Match on absolute path suffix: temp dirs live under a /var -> /private/var
        // symlink, which makes relativePath unreliable in tests.
        func found(_ suffix: String) -> Bool { files.contains { $0.url.path.hasSuffix(suffix) } }

        XCTAssertEqual(files.count, 4, "All markdown files should be found: \(files.map { $0.url.path })")
        XCTAssertTrue(found("plugin-a/README.md"), "plugin-a (next to .DS_Store) must not be skipped")
        XCTAssertTrue(found("plugin-a/skills/skill/SKILL.md"))
        XCTAssertTrue(found("plugin-b/README.md"))
        XCTAssertTrue(found("top.md"))
    }

    // Excluded *directories* must still be skipped entirely.
    func testExcludedDirectoryIsSkipped() throws {
        try write("keep.md")
        try write("node_modules/pkg/readme.md")
        try write("nested/.git/config.md")

        let files = FileScanner.scanFiles(in: tempRoot, excludedFolders: defaultExclusions())
        let paths = files.map { $0.url.path }

        XCTAssertTrue(paths.contains { $0.hasSuffix("keep.md") })
        XCTAssertFalse(paths.contains { $0.contains("node_modules") })
        XCTAssertFalse(paths.contains { $0.contains("/.git/") })
    }

    // The app's own temp pages (.markraw- prefix) must never appear, even with
    // Show All Files on — otherwise writing the preview page would re-trigger
    // the FSEvents rescan that lists it.
    func testMarkrawTempFilesAreAlwaysExcluded() throws {
        try write("doc.md")
        try write(".markraw-preview-ABC123.html")
        try write(".markraw-pdf-export-DEF456.html")

        let files = FileScanner.scanFiles(in: tempRoot, excludedFolders: defaultExclusions(), includeAllFiles: true)
        let names = Set(files.map { $0.url.lastPathComponent })

        XCTAssertTrue(names.contains("doc.md"))
        XCTAssertFalse(names.contains { $0.hasPrefix(".markraw-") })
    }

    // Only the app's own prefix is special-cased — a user's hidden markdown
    // file still shows up when Show All Files is on.
    func testOtherHiddenFilesStillListedWithIncludeAll() throws {
        try write("doc.md")
        try write(".hidden.md")

        let files = FileScanner.scanFiles(in: tempRoot, excludedFolders: defaultExclusions(), includeAllFiles: true)
        let names = Set(files.map { $0.url.lastPathComponent })

        XCTAssertTrue(names.contains(".hidden.md"))
    }

    // The excluded file itself must not be returned.
    func testExcludedFileIsNotReturned() throws {
        try write("doc.md")
        try write(".DS_Store")

        let files = FileScanner.scanFiles(in: tempRoot, excludedFolders: defaultExclusions(), includeAllFiles: true)
        let names = Set(files.map { $0.url.lastPathComponent })

        XCTAssertTrue(names.contains("doc.md"))
        XCTAssertFalse(names.contains(".DS_Store"))
    }
}
