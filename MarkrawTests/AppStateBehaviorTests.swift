// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import Combine
@testable import Markraw

/// Characterization tests that lock the current behavior of `AppState`'s
/// non-dialog methods before the testability refactor. Methods that present
/// AppKit modal dialogs (openFilePanel, openFolderPanel, newFile, saveAsFile,
/// createFileInFolder, createSubfolder) are intentionally NOT covered here —
/// they become testable in Phase 2 once dialogs move behind a seam.
@MainActor
final class AppStateBehaviorTests: XCTestCase {

    private var tempRoot: URL!
    private var app: AppState!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppStateBehaviorTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        // Resolve symlinks (/var -> /private/var) so URL comparisons match what
        // the directory enumerator returns.
        tempRoot = base.resolvingSymlinksInPath()
        app = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
    }

    override func tearDownWithError() throws {
        // Stop the FSEvents watcher so its C callback can't fire after the
        // AppState is torn down.
        app.stopFileWatchers()
        app = nil
        try? FileManager.default.removeItem(at: tempRoot)
    }

    @discardableResult
    private func write(_ relativePath: String, _ contents: String = "# Test") throws -> URL {
        let url = tempRoot.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Opening files & folders

    func testOpenFileAddsStandaloneAndOpensTab() throws {
        let url = try write("a.md")
        app.openFile(url)
        XCTAssertEqual(app.standaloneFiles.count, 1)
        XCTAssertEqual(app.tabs.count, 1)
        XCTAssertEqual(app.selectedFileURL, url)
    }

    func testOpeningSameFileTwiceReusesTab() throws {
        let url = try write("a.md")
        app.openFile(url)
        app.openFile(url)
        XCTAssertEqual(app.tabs.count, 1)
    }

    func testOpenFolderSelectsReadme() throws {
        try write("alpha.md")
        try write("README.md")
        app.openFolder(tempRoot)
        XCTAssertEqual(app.openFolders.count, 1)
        XCTAssertEqual(app.selectedFileURL?.lastPathComponent, "README.md")
    }

    func testOpenFolderWithoutReadmeSelectsFirstByCurrentSort() throws {
        // Newer "zebra.md" sits below older "alpha.md" alphabetically; the
        // default name-ascending sort should pick alpha.md.
        try write("zebra.md", "# old")
        try write("alpha.md", "# old")
        app.sortOrder = .nameAscending
        app.openFolder(tempRoot)
        XCTAssertEqual(app.selectedFileURL?.lastPathComponent, "alpha.md")
    }

    func testOpenFolderWithoutReadmeHonorsDateNewestSort() throws {
        // Regression: previously the auto-selected file was always the
        // alphabetically first one, even when the sidebar was sorted by date.
        try write("alpha.md", "# old")
        sleep(1)
        try write("zebra.md", "# new")
        app.sortOrder = .dateNewest
        app.openFolder(tempRoot)
        XCTAssertEqual(app.selectedFileURL?.lastPathComponent, "zebra.md")
    }

    // MARK: - Tab lifecycle

    func testClosingActiveTabSelectsAdjacent() throws {
        let a = try write("a.md")
        let b = try write("b.md")
        let c = try write("c.md")
        app.openFile(a); app.openFile(b); app.openFile(c) // active = c

        app.closeTab(app.activeTab!) // close c
        XCTAssertEqual(app.tabs.count, 2)
        XCTAssertEqual(app.selectedFileURL, b)
    }

    func testCloseOtherTabs() throws {
        let a = try write("a.md")
        let b = try write("b.md")
        app.openFile(a); app.openFile(b)
        let bTab = app.tabs.first { $0.fileURL == b }!
        app.closeOtherTabs(bTab)
        XCTAssertEqual(app.tabs.count, 1)
        XCTAssertEqual(app.selectedFileURL, b)
    }

    func testCloseAllTabs() throws {
        app.openFile(try write("a.md"))
        app.openFile(try write("b.md"))
        app.closeAllTabs()
        XCTAssertTrue(app.tabs.isEmpty)
        XCTAssertNil(app.activeTabID)
    }

    func testSelectNextAndPreviousWrapAround() throws {
        let a = try write("a.md")
        let b = try write("b.md")
        let c = try write("c.md")
        app.openFile(a); app.openFile(b); app.openFile(c) // active = c (index 2)

        app.selectNextTab() // wraps to index 0
        XCTAssertEqual(app.selectedFileURL, a)
        app.selectPreviousTab() // back to index 2
        XCTAssertEqual(app.selectedFileURL, c)
    }

    // MARK: - Local link navigation

    func testNavigateToSiblingMarkdown() throws {
        let index = try write("index.md")
        let other = try write("other.md")
        app.openFile(index)
        app.navigateToLocalMdFile(relativePath: "other.md")
        XCTAssertEqual(app.selectedFileURL, other)
    }

    func testNavigateToSubdirectoryMarkdown() throws {
        let index = try write("index.md")
        try write("sub/nested.md")
        app.openFile(index)
        app.navigateToLocalMdFile(relativePath: "sub/nested.md")
        XCTAssertEqual(app.selectedFileURL?.lastPathComponent, "nested.md")
    }

    func testNavigateToMissingFileIsNoop() throws {
        let index = try write("index.md")
        app.openFile(index)
        app.navigateToLocalMdFile(relativePath: "does-not-exist.md")
        XCTAssertEqual(app.selectedFileURL, index)
    }

    // MARK: - Folder management

    func testRescanPicksUpNewFile() async throws {
        try write("a.md")
        app.openFolder(tempRoot)
        let before = app.openFolders[0].files.count
        try write("b.md")
        await app.rescanAllFolders().value
        XCTAssertGreaterThan(app.openFolders[0].files.count, before)
    }

    // MARK: - Watcher lifecycle (app-activation observer)

    /// Wait until the workspace publishes a folder list satisfying `predicate`
    /// (the activation rescan is fire-and-forget, so there's no task to await).
    private func waitForFolderUpdate(timeout: TimeInterval = 5,
                                     where predicate: @escaping ([OpenFolder]) -> Bool) {
        let expectation = expectation(description: "workspace published expected folders")
        let sink = app.workspace.$openFolders.sink { folders in
            if predicate(folders) { expectation.fulfill() }
        }
        defer { sink.cancel() }
        wait(for: [expectation], timeout: timeout)
    }

    func testActivationRescanRunsWhileWatching() throws {
        try write("a.md")
        app.openFolder(tempRoot)
        app.startWatching()
        try write("b.md")
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        waitForFolderUpdate { $0.first?.files.count == 2 }
    }

    /// Assert that no rescan lands within a short grace period — the negative
    /// counterpart to the test above (an inverted expectation is the only way
    /// to check that fire-and-forget work was *not* scheduled).
    private func assertNoFolderUpdate(within interval: TimeInterval = 0.4) {
        let expectation = expectation(description: "no workspace publish")
        expectation.isInverted = true
        // dropFirst: @Published replays the current value on subscription.
        let sink = app.workspace.$openFolders.dropFirst().sink { _ in expectation.fulfill() }
        defer { sink.cancel() }
        wait(for: [expectation], timeout: interval)
    }

    func testStopFileWatchersRemovesActivationObserver() throws {
        try write("a.md")
        app.openFolder(tempRoot)
        app.startWatching()
        app.stopFileWatchers()
        try write("b.md")
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        assertNoFolderUpdate()
        XCTAssertEqual(app.openFolders[0].files.count, 1)
    }

    func testRepeatedStartWatchingDoesNotLeakObservers() throws {
        try write("a.md")
        app.openFolder(tempRoot)
        // .onAppear can call startWatching more than once per window; a single
        // stop must still tear everything down.
        app.startWatching()
        app.startWatching()
        app.stopFileWatchers()
        try write("b.md")
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        assertNoFolderUpdate()
        XCTAssertEqual(app.openFolders[0].files.count, 1)
    }

    func testRemoveFolderClearsActiveTab() throws {
        try write("only.md")
        app.openFolder(tempRoot) // selects the only file
        XCTAssertNotNil(app.activeTabID)
        app.removeFolder(app.openFolders[0])
        XCTAssertNil(app.activeTabID)
    }

    // MARK: - Edit / save

    func testHasUnsavedChangesReflectsEdits() throws {
        app.openFile(try write("a.md", "# Original"))
        XCTAssertFalse(app.hasUnsavedChanges)
        app.selectedContent = "# Edited"
        XCTAssertTrue(app.hasUnsavedChanges)
    }

    func testSaveCurrentFileWritesAndClearsUnsaved() throws {
        let url = try write("a.md", "# Original")
        app.openFile(url)
        app.selectedContent = "# Edited"
        app.saveCurrentFile()

        XCTAssertFalse(app.hasUnsavedChanges)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "# Edited")
    }

    func testDiscardAndNavigateResetsContentAndMoves() throws {
        let a = try write("a.md", "# A")
        let b = try write("b.md", "# B")
        app.openFile(a)
        app.selectedContent = "# Edited"
        app.pendingFileURL = b
        app.discardAndNavigate()

        XCTAssertEqual(app.selectedFileURL, b)
        let aTab = app.tabs.first { $0.fileURL == a }
        XCTAssertEqual(aTab?.content, "# A")
    }

    func testSaveAndNavigateWritesThenMoves() throws {
        let a = try write("a.md", "# A")
        let b = try write("b.md", "# B")
        app.openFile(a)
        app.selectedContent = "# Edited A"
        app.pendingFileURL = b
        app.saveAndNavigate()

        XCTAssertEqual(app.selectedFileURL, b)
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "# Edited A")
    }

    // MARK: - closeTab standalone cleanup (split between AppState and TabStore)

    func testClosingStandaloneFileTabRemovesStandaloneEntry() throws {
        let url = try write("solo.md")
        app.openFile(url)
        XCTAssertEqual(app.standaloneFiles.count, 1)

        app.closeTab(app.activeTab!)

        XCTAssertTrue(app.standaloneFiles.isEmpty, "Closing a standalone-file tab should drop the standalone entry")
        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testClosingFolderFileTabKeepsFileInFolder() throws {
        try write("a.md")
        app.openFolder(tempRoot) // opens a tab on a.md (a folder file, not standalone)
        let folderFileCount = app.openFolders[0].files.count

        app.closeTab(app.activeTab!)

        // The file stays in the folder and was never a standalone entry.
        XCTAssertEqual(app.openFolders[0].files.count, folderFileCount)
        XCTAssertTrue(app.standaloneFiles.isEmpty)
    }
}
