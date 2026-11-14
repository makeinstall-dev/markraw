// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import XCTest
@testable import Markraw

/// ⌘W closes the active tab only when the document window is in front;
/// in front of it, Settings, Help or About close instead.
@MainActor
final class CloseCommandRoutingTests: XCTestCase {

    private let a = URL(fileURLWithPath: "/v/a.md")

    private func makeApp() -> AppState {
        AppState(fileSystem: InMemoryFileSystem(files: [a: "# A"]), settings: isolatedSettings(), favorites: isolatedFavorites())
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                              styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        return window
    }

    func testClosesTheTabWhenTheDocumentWindowIsKey() {
        let app = makeApp()
        let window = makeWindow()
        app.hostWindow = window
        app.openFile(a)

        XCTAssertTrue(AppDelegate.tabOwnerForCloseCommand(keyWindow: window, activeState: app) === app)
    }

    func testAnotherKeyWindowClosesItselfNotTheTab() {
        let app = makeApp()
        app.hostWindow = makeWindow()
        app.openFile(a)
        let settings = makeWindow()

        XCTAssertNil(AppDelegate.tabOwnerForCloseCommand(keyWindow: settings, activeState: app))
        XCTAssertEqual(app.activeTab?.fileURL, a, "the document's tab stays open")
    }

    func testNoTabsLetsTheWindowClose() {
        let app = makeApp()
        let window = makeWindow()
        app.hostWindow = window

        XCTAssertNil(AppDelegate.tabOwnerForCloseCommand(keyWindow: window, activeState: app))
    }

    func testNoKeyWindowOrNoActiveStateDoesNothing() {
        let app = makeApp()
        app.hostWindow = makeWindow()
        app.openFile(a)

        XCTAssertNil(AppDelegate.tabOwnerForCloseCommand(keyWindow: nil, activeState: app))
        XCTAssertNil(AppDelegate.tabOwnerForCloseCommand(keyWindow: makeWindow(), activeState: nil))
    }
}
