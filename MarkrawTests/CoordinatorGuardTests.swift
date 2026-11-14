// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Reads from a seed; every write fails. Shared with WindowCloseGuardTests.
final class ReadOnlyFileSystem: FileSystemClient {
    private let seed: [String: String]
    init(seed: [URL: String]) {
        self.seed = Dictionary(uniqueKeysWithValues: seed.map { ($0.key.path, $0.value) })
    }
    func read(_ url: URL) throws -> String {
        guard let c = seed[url.path] else { throw CocoaError(.fileReadNoSuchFile) }
        return c
    }
    func readData(_ url: URL) throws -> Data { throw CocoaError(.fileReadNoSuchFile) }
    func write(_ string: String, to url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func writeData(_ data: Data, to url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func fileExists(_ url: URL) -> Bool { seed[url.path] != nil }
    func createDirectory(_ url: URL) throws {}
    func move(_ source: URL, to destination: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func removeItem(_ url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
}

/// Counts presented errors; every other dialog is declined.
final class ErrorRecordingDialogs: DialogService {
    private(set) var errorCount = 0
    func chooseOpenFiles() -> [URL] { [] }
    func chooseOpenFolders() -> [URL] { [] }
    func chooseSaveURL(title: String, suggestedName: String) -> URL? { nil }
    func choosePDFSaveURL(suggestedName: String, options: PDFExportOptions) -> (url: URL, options: PDFExportOptions)? { nil }
    func chooseHTMLSaveURL(suggestedName: String) -> URL? { nil }
    func promptForName(title: String, message: String, defaultName: String, confirmLabel: String) -> String? { nil }
    func confirm(title: String, message: String, confirmLabel: String, isDestructive: Bool) -> Bool { false }
    func presentError(title: String, message: String) { errorCount += 1 }
}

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
        XCTAssertEqual(app.pendingCloseTabs.map(\.fileURL), [a])
        XCTAssertEqual(app.tabs.count, 1, "Tab must not close while the prompt is pending")
    }

    func testCloseTabClosesImmediatelyWhenClean() {
        let app = makeApp()
        app.openFile(a)

        app.closeTabWithCheck(app.activeTab!)

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testCloseTabPromptsWhenDirtyInPreviewMode() {
        let app = makeApp()
        app.openFile(a)
        app.viewMode = .preview
        app.selectedContent = "# Edited" // dirty; the view mode doesn't matter

        app.closeTabWithCheck(app.activeTab!)

        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertEqual(app.tabs.count, 1)
    }

    func testClosingADirtyBackgroundTabPrompts() {
        let app = makeApp()
        app.openFile(a)
        let aTab = app.activeTab!
        aTab.content = "# Edited"
        app.openFile(b) // b is active, a is dirty in the background

        app.closeTabWithCheck(aTab)

        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertEqual(app.pendingCloseTabs.map(\.fileURL), [a])
        XCTAssertEqual(app.tabs.count, 2)
    }

    func testClosingACleanBackgroundTabWhileTheActiveOneIsDirtyDoesNotPrompt() {
        let app = makeApp()
        app.openFile(a)
        let aTab = app.activeTab!
        app.openFile(b)
        app.viewMode = .edit
        app.selectedContent = "# Edited B" // the active tab is dirty, a is clean

        app.closeTabWithCheck(aTab)

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertEqual(app.tabs.map(\.fileURL), [b])
    }

    func testDiscardClosesThePendingTabNotTheActiveOne() {
        let app = makeApp()
        app.openFile(a)
        let aTab = app.activeTab!
        aTab.content = "# Edited A"
        app.openFile(b)
        app.selectedContent = "# Edited B" // active tab b is dirty too

        app.closeTabWithCheck(aTab)
        app.discardPendingTabsAndClose()

        XCTAssertEqual(app.tabs.map(\.fileURL), [b])
        XCTAssertEqual(app.selectedContent, "# Edited B", "The active tab's edits must survive")
        XCTAssertTrue(app.pendingCloseTabs.isEmpty)
    }

    func testSaveWritesThePendingTabNotTheActiveOne() throws {
        let fs = InMemoryFileSystem(files: [a: "# A", b: "# B"])
        let app = AppState(fileSystem: fs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(a)
        let aTab = app.activeTab!
        aTab.content = "# Saved A"
        app.openFile(b)
        app.selectedContent = "# Unsaved B"

        app.closeTabWithCheck(aTab)
        app.savePendingTabsAndClose()

        XCTAssertEqual(try fs.read(a), "# Saved A")
        XCTAssertEqual(try fs.read(b), "# B", "Only the tab being closed is saved")
        XCTAssertEqual(app.tabs.map(\.fileURL), [b])
        XCTAssertTrue(app.hasUnsavedChanges)
    }

    func testCancelKeepsEveryTabAndItsEdits() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"

        app.closeTabWithCheck(app.activeTab!)
        app.cancelPendingClose()

        XCTAssertEqual(app.tabs.count, 1)
        XCTAssertEqual(app.selectedContent, "# Edited")
        XCTAssertTrue(app.pendingCloseTabs.isEmpty)
    }

    func testSaveFailureKeepsThatTabOpen() {
        let dialogs = ErrorRecordingDialogs()
        let app = AppState(
            fileSystem: ReadOnlyFileSystem(seed: [a: "# A", b: "# B"]),
            dialogs: dialogs,
            settings: isolatedSettings(),
            favorites: isolatedFavorites()
        )
        app.openFile(a)
        app.selectedContent = "# Edited"
        app.openFile(b)

        app.closeAllTabs()
        app.savePendingTabsAndClose()

        XCTAssertEqual(app.tabs.map(\.fileURL), [a], "The unsaved tab stays; the clean one closes")
        XCTAssertEqual(app.selectedContent, "# Edited")
        XCTAssertEqual(dialogs.errorCount, 1)
    }

    // MARK: - Close Others / Close All

    func testCloseAllWithADirtyTabPromptsOnceForTheBatch() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"
        app.openFile(b)

        app.closeAllTabs()

        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertEqual(app.pendingCloseTabs.count, 2)
        XCTAssertEqual(app.pendingUnsavedCloseTabs.map(\.fileURL), [a])
        XCTAssertEqual(app.tabs.count, 2, "Nothing closes until the prompt is answered")

        app.discardPendingTabsAndClose()
        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testCloseOthersWithADirtyOtherTabPrompts() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"
        app.openFile(b)

        app.closeOtherTabs(app.activeTab!)

        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertEqual(app.pendingCloseTabs.map(\.fileURL), [a])
    }

    func testCloseOthersWhenOnlyTheKeptTabIsDirtyDoesNotPrompt() {
        let app = makeApp()
        app.openFile(a)
        app.openFile(b)
        app.selectedContent = "# Edited B"

        app.closeOtherTabs(app.activeTab!)

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertEqual(app.tabs.map(\.fileURL), [b])
        XCTAssertEqual(app.selectedContent, "# Edited B")
    }

    func testCloseAllWhenCleanClosesWithoutPrompt() {
        let app = makeApp()
        app.openFile(a)
        app.openFile(b)

        app.closeAllTabs()

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertTrue(app.tabs.isEmpty)
    }

    // MARK: - Removing a file from the Files section

    private func item(_ url: URL) -> MarkdownFileItem {
        MarkdownFileItem(url: url, relativePath: url.lastPathComponent)
    }

    func testRemoveClosesTheFilesTabAndTakesItOffTheList() {
        let app = makeApp()
        app.openFile(a)
        app.openFile(b)

        app.removeStandaloneFile(item(b))

        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertEqual(app.tabs.map(\.fileURL), [a])
        XCTAssertEqual(app.standaloneFiles.map(\.url), [a])
    }

    func testRemoveOfABackgroundFileKeepsTheActiveTab() {
        let app = makeApp()
        app.openFile(a)
        app.openFile(b) // active

        app.removeStandaloneFile(item(a))

        XCTAssertEqual(app.tabs.map(\.fileURL), [b])
        XCTAssertEqual(app.selectedFileURL, b)
        XCTAssertEqual(app.standaloneFiles.map(\.url), [b])
    }

    func testRemoveWithUnsavedEditsAsksThenDiscardRemovesBoth() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"

        app.removeStandaloneFile(item(a))

        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertEqual(app.tabs.count, 1, "Nothing closes while the prompt is pending")
        XCTAssertEqual(app.standaloneFiles.map(\.url), [a])

        app.discardPendingTabsAndClose()

        XCTAssertTrue(app.tabs.isEmpty)
        XCTAssertTrue(app.standaloneFiles.isEmpty)
    }

    func testRemoveWithUnsavedEditsCancelKeepsTheTabAndTheEntry() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"

        app.removeStandaloneFile(item(a))
        app.cancelPendingClose()

        XCTAssertEqual(app.tabs.map(\.fileURL), [a])
        XCTAssertEqual(app.selectedContent, "# Edited")
        XCTAssertEqual(app.standaloneFiles.map(\.url), [a])
    }

    func testRemoveOfAFileWithNoTabTakesItOffTheList() {
        let app = makeApp()
        app.openFile(a)
        app.closeTabWithCheck(app.activeTab!) // closing also drops the entry
        app.workspace.addStandaloneFile(b)    // listed, no tab

        app.removeStandaloneFile(item(b))

        XCTAssertTrue(app.standaloneFiles.isEmpty)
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
