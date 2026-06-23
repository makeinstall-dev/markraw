// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class TabStateTests: XCTestCase {

    // MARK: - Helpers

    private func tempFile(name: String, content: String = "# Test") -> URL {
        let dir = FileManager.default.temporaryDirectory
        let url = dir.appendingPathComponent(name)
        try? content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    override func tearDown() {
        super.tearDown()
        // Clean up UserDefaults
        UserDefaults.standard.removeObject(forKey: "savedSession")
    }

    // MARK: - Tab Creation

    func testTabCreation() {
        let url = tempFile(name: "tab-test-create.md", content: "# Hello")
        let tab = TabState(fileURL: url)

        XCTAssertEqual(tab.fileURL, url)
        XCTAssertEqual(tab.content, "# Hello")
        XCTAssertFalse(tab.canGoBack)
        XCTAssertFalse(tab.canGoForward)
        XCTAssertEqual(tab.tableOfContents.count, 1)
        XCTAssertEqual(tab.tableOfContents.first?.text, "Hello")
    }

    // MARK: - Tab Navigation

    func testTabNavigationPushesHistory() {
        let url1 = tempFile(name: "tab-test-nav1.md", content: "# Page 1")
        let url2 = tempFile(name: "tab-test-nav2.md", content: "# Page 2")

        let tab = TabState(fileURL: url1)
        XCTAssertFalse(tab.canGoBack)

        tab.navigate(to: url2)
        XCTAssertEqual(tab.fileURL, url2)
        XCTAssertEqual(tab.content, "# Page 2")
        XCTAssertTrue(tab.canGoBack)
        XCTAssertFalse(tab.canGoForward)
    }

    func testTabGoBack() {
        let url1 = tempFile(name: "tab-test-back1.md", content: "# Page 1")
        let url2 = tempFile(name: "tab-test-back2.md", content: "# Page 2")

        let tab = TabState(fileURL: url1)
        tab.navigate(to: url2)
        tab.goBack()

        XCTAssertEqual(tab.fileURL, url1)
        XCTAssertEqual(tab.content, "# Page 1")
        XCTAssertFalse(tab.canGoBack)
        XCTAssertTrue(tab.canGoForward)
    }

    func testTabGoForward() {
        let url1 = tempFile(name: "tab-test-fwd1.md", content: "# Page 1")
        let url2 = tempFile(name: "tab-test-fwd2.md", content: "# Page 2")

        let tab = TabState(fileURL: url1)
        tab.navigate(to: url2)
        tab.goBack()
        tab.goForward()

        XCTAssertEqual(tab.fileURL, url2)
        XCTAssertEqual(tab.content, "# Page 2")
        XCTAssertTrue(tab.canGoBack)
        XCTAssertFalse(tab.canGoForward)
    }

    func testNavigationClearsForwardStack() {
        let url1 = tempFile(name: "tab-test-clr1.md", content: "# Page 1")
        let url2 = tempFile(name: "tab-test-clr2.md", content: "# Page 2")
        let url3 = tempFile(name: "tab-test-clr3.md", content: "# Page 3")

        let tab = TabState(fileURL: url1)
        tab.navigate(to: url2)
        tab.goBack()
        XCTAssertTrue(tab.canGoForward)

        // Navigating to a new page clears forward stack
        tab.navigate(to: url3)
        XCTAssertFalse(tab.canGoForward)
        XCTAssertTrue(tab.canGoBack)
    }

    // MARK: - AppState Tab Management

    func testOpenInTabCreatesTab() {
        let appState = AppState()
        let url = tempFile(name: "tab-test-open.md")

        appState.openInTab(url)

        XCTAssertEqual(appState.tabs.count, 1)
        XCTAssertEqual(appState.activeTab?.fileURL, url)
    }

    func testOpenInTabSameURLSelectsExisting() {
        let appState = AppState()
        let url = tempFile(name: "tab-test-dedup.md")

        appState.openInTab(url)
        appState.openInTab(url)

        XCTAssertEqual(appState.tabs.count, 1)
    }

    func testOpenInTabMultipleURLs() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-multi1.md")
        let url2 = tempFile(name: "tab-test-multi2.md")

        appState.openInTab(url1)
        appState.openInTab(url2)

        XCTAssertEqual(appState.tabs.count, 2)
        XCTAssertEqual(appState.activeTab?.fileURL, url2)
    }

    // MARK: - Close Tab

    func testCloseTabSelectsAdjacent() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-close1.md")
        let url2 = tempFile(name: "tab-test-close2.md")
        let url3 = tempFile(name: "tab-test-close3.md")

        appState.openInTab(url1)
        appState.openInTab(url2)
        appState.openInTab(url3)

        // Active is url3 (last opened), close it
        appState.closeTab(appState.tabs[2])

        XCTAssertEqual(appState.tabs.count, 2)
        // Should select the tab at the same index or the last one
        XCTAssertNotNil(appState.activeTab)
    }

    func testCloseMiddleTabSelectsNext() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-mid1.md")
        let url2 = tempFile(name: "tab-test-mid2.md")
        let url3 = tempFile(name: "tab-test-mid3.md")

        appState.openInTab(url1)
        appState.openInTab(url2)
        appState.openInTab(url3)

        // Select the middle tab and close it
        let middleTab = appState.tabs[1]
        appState.selectTab(middleTab)
        appState.closeTab(middleTab)

        XCTAssertEqual(appState.tabs.count, 2)
        // Should select the tab that's now at index 1 (was url3)
        XCTAssertEqual(appState.activeTab?.fileURL, url3)
    }

    func testCloseLastRemainingTab() {
        let appState = AppState()
        let url = tempFile(name: "tab-test-last.md")

        appState.openInTab(url)
        appState.closeTab(appState.tabs[0])

        XCTAssertTrue(appState.tabs.isEmpty)
        XCTAssertNil(appState.activeTab)
        XCTAssertNil(appState.selectedFileURL)
    }

    // MARK: - Close Others / Close All

    func testCloseOtherTabs() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-others1.md")
        let url2 = tempFile(name: "tab-test-others2.md")
        let url3 = tempFile(name: "tab-test-others3.md")

        appState.openInTab(url1)
        appState.openInTab(url2)
        appState.openInTab(url3)

        let keepTab = appState.tabs[1]
        appState.closeOtherTabs(keepTab)

        XCTAssertEqual(appState.tabs.count, 1)
        XCTAssertEqual(appState.activeTab?.fileURL, url2)
    }

    func testCloseAllTabs() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-all1.md")
        let url2 = tempFile(name: "tab-test-all2.md")

        appState.openInTab(url1)
        appState.openInTab(url2)
        appState.closeAllTabs()

        XCTAssertTrue(appState.tabs.isEmpty)
        XCTAssertNil(appState.activeTab)
    }

    // MARK: - Tab Cycling

    func testSelectNextTab() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-next1.md")
        let url2 = tempFile(name: "tab-test-next2.md")
        let url3 = tempFile(name: "tab-test-next3.md")

        appState.openInTab(url1)
        appState.openInTab(url2)
        appState.openInTab(url3)

        // Active is url3 (index 2)
        appState.selectNextTab()
        // Should wrap around to url1 (index 0)
        XCTAssertEqual(appState.activeTab?.fileURL, url1)
    }

    func testSelectPreviousTab() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-prev1.md")
        let url2 = tempFile(name: "tab-test-prev2.md")

        appState.openInTab(url1)
        appState.openInTab(url2)

        // Active is url2 (index 1)
        appState.selectPreviousTab()
        XCTAssertEqual(appState.activeTab?.fileURL, url1)
    }

    func testSelectPreviousTabWraps() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-prevw1.md")
        let url2 = tempFile(name: "tab-test-prevw2.md")

        appState.openInTab(url1)
        appState.openInTab(url2)

        // Select first tab, then go previous
        appState.selectTab(appState.tabs[0])
        appState.selectPreviousTab()
        // Should wrap to last tab
        XCTAssertEqual(appState.activeTab?.fileURL, url2)
    }

    // MARK: - Navigation History is Per-Tab

    func testNavigationHistoryIsPerTab() {
        let appState = AppState()
        let url1 = tempFile(name: "tab-test-hist1.md", content: "# File 1")
        let url2 = tempFile(name: "tab-test-hist2.md", content: "# File 2")
        let url3 = tempFile(name: "tab-test-hist3.md", content: "# File 3")

        // Create tab 1 and navigate within it
        appState.openInTab(url1)
        let tab1 = appState.tabs[0]
        tab1.navigate(to: url2)
        XCTAssertTrue(tab1.canGoBack)

        // Create tab 2 -- it should have its own empty history
        appState.openInTab(url3)
        let tab2 = appState.tabs[1]
        XCTAssertFalse(tab2.canGoBack)
        XCTAssertFalse(tab2.canGoForward)

        // Switch back to tab 1 -- its history should still be there
        appState.selectTab(tab1)
        XCTAssertTrue(appState.canGoBack)
    }

    // MARK: - Compatibility Shims

    func testSelectedFileURLDelegatesToActiveTab() {
        let appState = AppState()
        let url = tempFile(name: "tab-test-shim.md", content: "# Shim")

        appState.openInTab(url)

        XCTAssertEqual(appState.selectedFileURL, url)
        XCTAssertEqual(appState.selectedContent, "# Shim")
        XCTAssertEqual(appState.tableOfContents.count, 1)
    }

    func testSelectedFileURLIsNilWithNoTabs() {
        let appState = AppState()

        XCTAssertNil(appState.selectedFileURL)
        XCTAssertEqual(appState.selectedContent, "")
        XCTAssertTrue(appState.tableOfContents.isEmpty)
        XCTAssertFalse(appState.canGoBack)
        XCTAssertFalse(appState.canGoForward)
    }

    // MARK: - File loading via injected FileSystemClient

    func testLoadsContentFromInjectedFileSystem() {
        let url = URL(fileURLWithPath: "/virtual/doc.md")
        let fs = InMemoryFileSystem(files: [url: "# Hello\n\nbody"])
        let tab = TabState(fileURL: url, fs: fs)
        XCTAssertEqual(tab.content, "# Hello\n\nbody")
        XCTAssertEqual(tab.contentOnDisk, tab.content)
        XCTAssertEqual(tab.tableOfContents.first?.text, "Hello")
    }

    func testShowsErrorContentWhenReadFails() {
        let url = URL(fileURLWithPath: "/virtual/missing.md")
        let tab = TabState(fileURL: url, fs: InMemoryFileSystem()) // empty fs → read throws
        XCTAssertTrue(tab.content.contains("Could not read file"))
    }

    // MARK: - External change detection

    func testExternalChangeWithNoLocalEditsReloadsSilently() {
        let url = URL(fileURLWithPath: "/virtual/ext-clean.md")
        let fs = InMemoryFileSystem(files: [url: "# Original"])
        let tab = TabState(fileURL: url, fs: fs)

        // Another process rewrites the file.
        try? fs.write("# Updated externally", to: url)
        tab.checkForExternalChanges()

        XCTAssertEqual(tab.content, "# Updated externally")
        XCTAssertEqual(tab.contentOnDisk, "# Updated externally")
        XCTAssertEqual(tab.tableOfContents.first?.text, "Updated externally")
        XCTAssertFalse(tab.hasExternalChange)
    }

    func testExternalChangeWithLocalEditsRaisesConflict() {
        let url = URL(fileURLWithPath: "/virtual/ext-conflict.md")
        let fs = InMemoryFileSystem(files: [url: "# Original"])
        let tab = TabState(fileURL: url, fs: fs)

        // Unsaved local edit, then an external write.
        tab.content = "# My local edit"
        try? fs.write("# Changed on disk", to: url)
        tab.checkForExternalChanges()

        XCTAssertTrue(tab.hasExternalChange)
        // Local edit is preserved while the conflict is unresolved.
        XCTAssertEqual(tab.content, "# My local edit")
    }

    func testNoExternalChangeWhenDiskMatchesBaseline() {
        let url = URL(fileURLWithPath: "/virtual/ext-none.md")
        let fs = InMemoryFileSystem(files: [url: "# Original"])
        let tab = TabState(fileURL: url, fs: fs)

        tab.content = "# Local edit only"
        tab.checkForExternalChanges() // disk unchanged

        XCTAssertFalse(tab.hasExternalChange)
        XCTAssertEqual(tab.content, "# Local edit only")
    }

    func testReloadFromDiskDiscardsLocalEdits() {
        let url = URL(fileURLWithPath: "/virtual/ext-reload.md")
        let fs = InMemoryFileSystem(files: [url: "# Original"])
        let tab = TabState(fileURL: url, fs: fs)

        tab.content = "# My local edit"
        try? fs.write("# Disk wins", to: url)
        tab.checkForExternalChanges()
        XCTAssertTrue(tab.hasExternalChange)

        tab.reloadFromDisk()

        XCTAssertEqual(tab.content, "# Disk wins")
        XCTAssertEqual(tab.contentOnDisk, "# Disk wins")
        XCTAssertFalse(tab.hasExternalChange)
    }

    func testKeepLocalVersionAdoptsDiskAsBaseline() {
        let url = URL(fileURLWithPath: "/virtual/ext-keep.md")
        let fs = InMemoryFileSystem(files: [url: "# Original"])
        let tab = TabState(fileURL: url, fs: fs)

        tab.content = "# My local edit"
        try? fs.write("# Changed on disk", to: url)
        tab.checkForExternalChanges()
        XCTAssertTrue(tab.hasExternalChange)

        tab.keepLocalVersion()

        XCTAssertFalse(tab.hasExternalChange)
        // Edit kept; baseline now matches disk so the edit reads as unsaved.
        XCTAssertEqual(tab.content, "# My local edit")
        XCTAssertEqual(tab.contentOnDisk, "# Changed on disk")
        XCTAssertNotEqual(tab.content, tab.contentOnDisk)
    }

    func testResolvedExternalRevertClearsStaleConflict() {
        let url = URL(fileURLWithPath: "/virtual/ext-revert.md")
        let fs = InMemoryFileSystem(files: [url: "# Original"])
        let tab = TabState(fileURL: url, fs: fs)

        tab.content = "# My local edit"
        try? fs.write("# Changed on disk", to: url)
        tab.checkForExternalChanges()
        XCTAssertTrue(tab.hasExternalChange)

        // The other editor reverts back to our baseline.
        try? fs.write("# Original", to: url)
        tab.checkForExternalChanges()

        XCTAssertFalse(tab.hasExternalChange)
    }

}
