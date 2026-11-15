// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class SettingsStoreTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "SettingsStoreTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testDefaults() {
        let store = SettingsStore(defaults: defaults)
        XCTAssertFalse(store.showAllFiles)
        XCTAssertEqual(store.sortOrder, .nameAscending)
        XCTAssertTrue(store.excludedFolders.contains("node_modules"))
        XCTAssertTrue(store.excludedFolders.contains(".git"))
    }

    func testShowFrontMatterDefaultsOnAndPersists() {
        XCTAssertTrue(SettingsStore(defaults: defaults).showFrontMatter)
        SettingsStore(defaults: defaults).showFrontMatter = false
        XCTAssertFalse(SettingsStore(defaults: defaults).showFrontMatter)
        XCTAssertEqual(SettingsStore.showFrontMatterKey, "showFrontMatter")
    }

    func testShowAllFilesPersists() {
        SettingsStore(defaults: defaults).showAllFiles = true
        XCTAssertTrue(SettingsStore(defaults: defaults).showAllFiles)
    }

    func testSortOrderRoundTrips() {
        SettingsStore(defaults: defaults).sortOrder = .dateNewest
        XCTAssertEqual(SettingsStore(defaults: defaults).sortOrder, .dateNewest)
    }

    func testExcludedFoldersParsingTrimsAndDropsEmpties() {
        let store = SettingsStore(defaults: defaults)
        store.excludedFoldersRaw = "foo, bar ,, baz "
        XCTAssertEqual(store.excludedFolders, ["foo", "bar", "baz"])
    }

    func testAppStateDelegatesToSettings() {
        let settings = SettingsStore(defaults: defaults)
        let app = AppState(settings: settings, favorites: isolatedFavorites())
        app.showAllFiles = true
        app.sortOrder = .dateOldest
        XCTAssertTrue(settings.showAllFiles)
        XCTAssertEqual(settings.sortOrder, .dateOldest)
        app.stopFileWatchers()
    }

    // MARK: - Font sizes

    func testFontSizeDefaults() {
        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.editorFontSize, SettingsStore.defaultEditorFontSize)
        XCTAssertEqual(store.previewFontSize, SettingsStore.defaultPreviewFontSize)
    }

    func testFontSizesPersist() {
        let store = SettingsStore(defaults: defaults)
        store.editorFontSize = 18
        store.previewFontSize = 22
        let reread = SettingsStore(defaults: defaults)
        XCTAssertEqual(reread.editorFontSize, 18)
        XCTAssertEqual(reread.previewFontSize, 22)
    }

    func testAppStateClampsFontSizes() {
        let app = AppState(settings: SettingsStore(defaults: defaults), favorites: isolatedFavorites())
        app.editorFontSize = 1000
        XCTAssertEqual(app.editorFontSize, AppState.editorFontRange.upperBound)
        app.editorFontSize = 0
        XCTAssertEqual(app.editorFontSize, AppState.editorFontRange.lowerBound)
        app.previewFontSize = 1000
        XCTAssertEqual(app.previewFontSize, AppState.previewFontRange.upperBound)
        app.stopFileWatchers()
    }

    func testActiveFontCommandsTargetSurfaceByViewMode() {
        let app = AppState(settings: SettingsStore(defaults: defaults), favorites: isolatedFavorites())

        // Preview mode → preview font; editor untouched.
        app.viewMode = .preview
        let editorBefore = app.editorFontSize
        app.increaseActiveFontSize()
        XCTAssertEqual(app.previewFontSize, SettingsStore.defaultPreviewFontSize + 1)
        XCTAssertEqual(app.editorFontSize, editorBefore)

        // Edit mode → editor font; preview untouched.
        app.viewMode = .edit
        let previewBefore = app.previewFontSize
        app.decreaseActiveFontSize()
        XCTAssertEqual(app.editorFontSize, SettingsStore.defaultEditorFontSize - 1)
        XCTAssertEqual(app.previewFontSize, previewBefore)

        // Reset restores the editor default in edit mode.
        app.resetActiveFontSize()
        XCTAssertEqual(app.editorFontSize, SettingsStore.defaultEditorFontSize)
        app.stopFileWatchers()
    }
}
