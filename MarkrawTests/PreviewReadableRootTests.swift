// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// `AppState.previewReadableRoot(for:)` — the folder a rendered page may load
/// local images from: the outermost open folder containing the file, else the
/// file's own folder.
@MainActor
final class PreviewReadableRootTests: XCTestCase {
    private func makeApp(folders: [String]) -> AppState {
        let app = AppState(fileSystem: InMemoryFileSystem(), settings: isolatedSettings(), favorites: isolatedFavorites())
        for path in folders { app.workspace.addFolder(URL(fileURLWithPath: path)) }
        return app
    }

    func testFileInsideOpenFolderUsesThatFolder() {
        let app = makeApp(folders: ["/repo"])
        let file = URL(fileURLWithPath: "/repo/plugins/claude/README.md")
        XCTAssertEqual(app.previewReadableRoot(for: file).path, "/repo")
    }

    func testNestedOpenFoldersPickOutermost() {
        let app = makeApp(folders: ["/repo/plugins", "/repo"])
        let file = URL(fileURLWithPath: "/repo/plugins/claude/README.md")
        XCTAssertEqual(app.previewReadableRoot(for: file).path, "/repo")
    }

    func testStandaloneFileFallsBackToItsFolder() {
        let app = makeApp(folders: ["/repo"])
        let file = URL(fileURLWithPath: "/elsewhere/notes/a.md")
        XCTAssertEqual(app.previewReadableRoot(for: file).path, "/elsewhere/notes")
    }

    func testPrefixSiblingFolderDoesNotMatch() {
        let app = makeApp(folders: ["/repo"])
        let file = URL(fileURLWithPath: "/repo-private/a.md")
        XCTAssertEqual(app.previewReadableRoot(for: file).path, "/repo-private")
    }
}
