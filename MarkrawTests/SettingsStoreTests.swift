// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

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
        let app = AppState(settings: settings)
        app.showAllFiles = true
        app.sortOrder = .dateOldest
        XCTAssertTrue(settings.showAllFiles)
        XCTAssertEqual(settings.sortOrder, .dateOldest)
        app.stopFileWatchers()
    }
}
