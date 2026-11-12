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

    // MARK: - Opening a favorite

    func testOpeningFavoriteWithUnsavedEditsInEditModeOpensItAndKeepsTheEdits() {
        let app = makeApp()
        app.openFile(a)
        app.viewMode = .edit
        app.selectedContent = "# Edited" // dirty

        FavoritesPanelView.open(b, in: app)

        XCTAssertEqual(app.selectedFileURL, b)
        XCTAssertEqual(app.tabs.count, 2)
        let aTab = app.tabs.first { $0.fileURL == a }
        XCTAssertEqual(aTab?.content, "# Edited", "The edits stay in their tab")
        XCTAssertEqual(aTab?.contentOnDisk, "# A", "Nothing is saved or discarded")
    }

    func testOpeningFavoriteWithUnsavedEditsInSplitModeOpensIt() {
        let app = makeApp()
        app.openFile(a)
        app.viewMode = .split
        app.selectedContent = "# Edited"

        FavoritesPanelView.open(b, in: app)

        XCTAssertEqual(app.selectedFileURL, b)
    }

    func testOpeningFavoriteWhenCleanOpensIt() {
        let app = makeApp()
        app.openFile(a)

        FavoritesPanelView.open(b, in: app)

        XCTAssertEqual(app.selectedFileURL, b)
    }
}
