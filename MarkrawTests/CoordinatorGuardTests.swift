// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Tests for the unsaved-changes guard routing that stays in AppState (the
/// coordinator) rather than in the extracted stores.
@MainActor
final class CoordinatorGuardTests: XCTestCase {

    private let a = URL(fileURLWithPath: "/v/a.md")
    private let b = URL(fileURLWithPath: "/v/b.md")

    private func makeApp() -> AppState {
        AppState(fileSystem: InMemoryFileSystem(files: [a: "# A", b: "# B"]), settings: isolatedSettings(), favorites: isolatedFavorites())
    }

    // MARK: - closeTabWithCheck

    func testCloseTabPromptsWhenDirtyInEditMode() {
        let app = makeApp()
        app.openFile(a)
        app.viewMode = .edit
        app.selectedContent = "# Edited" // now dirty

        app.closeTabWithCheck(app.activeTab!)

        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertNotNil(app.pendingCloseTab)
        XCTAssertEqual(app.tabs.count, 1, "Tab must not close while the prompt is pending")
    }

    func testCloseTabClosesImmediatelyWhenClean() {
        let app = makeApp()
        app.openFile(a)

        app.closeTabWithCheck(app.activeTab!)

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testCloseTabClosesWhenDirtyButInPreviewMode() {
        let app = makeApp()
        app.openFile(a)
        app.viewMode = .preview
        app.selectedContent = "# Edited" // dirty, but preview mode → no guard

        app.closeTabWithCheck(app.activeTab!)

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertTrue(app.tabs.isEmpty)
    }

    // MARK: - selectFileWithUnsavedCheck

    func testSelectFilePromptsWhenDirty() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited" // dirty

        app.selectFileWithUnsavedCheck(b)

        XCTAssertTrue(app.showUnsavedAlert)
        XCTAssertEqual(app.pendingFileURL, b)
        XCTAssertEqual(app.selectedFileURL, a, "Navigation must wait for the prompt")
    }

    func testSelectFileNavigatesWhenClean() {
        let app = makeApp()
        app.openFile(a)

        app.selectFileWithUnsavedCheck(b)

        XCTAssertFalse(app.showUnsavedAlert)
        XCTAssertEqual(app.selectedFileURL, b)
    }
}
