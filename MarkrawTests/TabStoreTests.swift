// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class TabStoreTests: XCTestCase {

    private let a = URL(fileURLWithPath: "/v/a.md")
    private let b = URL(fileURLWithPath: "/v/b.md")
    private let c = URL(fileURLWithPath: "/v/c.md")

    private func makeStore() -> TabStore {
        TabStore(fs: InMemoryFileSystem(files: [a: "# A", b: "# B", c: "# C"]))
    }

    func testOpenInTabCreatesAndSelects() {
        let store = makeStore()
        store.openInTab(a)
        XCTAssertEqual(store.tabs.count, 1)
        XCTAssertEqual(store.activeTab?.fileURL, a)
    }

    func testOpenInTabDedupsExistingURL() {
        let store = makeStore()
        store.openInTab(a)
        store.openInTab(a)
        XCTAssertEqual(store.tabs.count, 1)
    }

    func testCloseActiveTabSelectsAdjacent() {
        let store = makeStore()
        store.openInTab(a); store.openInTab(b); store.openInTab(c) // active = c
        store.closeTab(store.activeTab!)
        XCTAssertEqual(store.tabs.count, 2)
        XCTAssertEqual(store.activeTab?.fileURL, b)
    }

    func testCloseOtherTabs() {
        let store = makeStore()
        store.openInTab(a); store.openInTab(b)
        let bTab = store.tabs.first { $0.fileURL == b }!
        store.closeOtherTabs(bTab)
        XCTAssertEqual(store.tabs.count, 1)
        XCTAssertEqual(store.activeTab?.fileURL, b)
    }

    func testCloseAllTabs() {
        let store = makeStore()
        store.openInTab(a); store.openInTab(b)
        store.closeAllTabs()
        XCTAssertTrue(store.tabs.isEmpty)
        XCTAssertNil(store.activeTabID)
    }

    func testSelectNextAndPreviousWrapAround() {
        let store = makeStore()
        store.openInTab(a); store.openInTab(b); store.openInTab(c) // active = c (index 2)
        store.selectNextTab()
        XCTAssertEqual(store.activeTab?.fileURL, a)
        store.selectPreviousTab()
        XCTAssertEqual(store.activeTab?.fileURL, c)
    }
}
