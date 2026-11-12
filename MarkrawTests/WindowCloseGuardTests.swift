// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import XCTest
@testable import Markraw

/// Stand-in for SwiftUI's window delegate: records what reaches it.
private final class RecordingDelegate: NSObject, NSWindowDelegate {
    var shouldCloseResult = true
    private(set) var shouldCloseCalls = 0
    private(set) var resizeCalls = 0
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        shouldCloseCalls += 1
        return shouldCloseResult
    }
    func windowDidResize(_ notification: Notification) { resizeCalls += 1 }
    private(set) var willCloseCalls = 0
    func windowWillClose(_ notification: Notification) { willCloseCalls += 1 }
}

@MainActor
final class WindowCloseGuardTests: XCTestCase {

    private let a = URL(fileURLWithPath: "/v/a.md")
    private let b = URL(fileURLWithPath: "/v/b.md")

    private func makeApp() -> AppState {
        AppState(fileSystem: InMemoryFileSystem(files: [a: "# A", b: "# B"]), settings: isolatedSettings(), favorites: isolatedFavorites())
    }

    // MARK: - AppState.windowShouldClose

    func testCleanWindowClosesWithoutPrompt() {
        let app = makeApp()
        app.openFile(a)
        var closed = false

        XCTAssertTrue(app.windowShouldClose(isTerminating: false) { closed = true })
        XCTAssertFalse(app.showCloseTabAlert)
        XCTAssertFalse(closed, "Returning true closes the window; the continuation is for later")
    }

    func testWindowWithUnsavedTabPromptsAndStaysOpen() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"
        app.openFile(b)
        var closed = false

        XCTAssertFalse(app.windowShouldClose(isTerminating: false) { closed = true })
        XCTAssertTrue(app.showCloseTabAlert)
        XCTAssertEqual(app.pendingCloseTabs.map(\.fileURL), [a], "Only the unsaved tabs are asked about")
        XCTAssertFalse(closed)
        XCTAssertEqual(app.tabs.count, 2)
    }

    func testDiscardThenClosesTheWindow() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"
        var closed = false

        _ = app.windowShouldClose(isTerminating: false) { closed = true }
        app.discardPendingTabsAndClose()

        XCTAssertTrue(closed)
    }

    func testSaveThenClosesTheWindow() throws {
        let fs = InMemoryFileSystem(files: [a: "# A"])
        let app = AppState(fileSystem: fs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(a)
        app.selectedContent = "# Saved"
        var closed = false

        _ = app.windowShouldClose(isTerminating: false) { closed = true }
        app.savePendingTabsAndClose()

        XCTAssertEqual(try fs.read(a), "# Saved")
        XCTAssertTrue(closed)
    }

    func testCancelKeepsTheWindowAndALaterTabCloseDoesNotCloseIt() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"
        var closed = false

        _ = app.windowShouldClose(isTerminating: false) { closed = true }
        app.cancelPendingClose()
        XCTAssertFalse(closed)

        // The cancelled window close mustn't ride along with a later tab close.
        app.closeTabWithCheck(app.activeTab!)
        app.discardPendingTabsAndClose()
        XCTAssertFalse(closed)
    }

    func testAFailedSaveKeepsTheWindowOpen() {
        let dialogs = ErrorRecordingDialogs()
        let app = AppState(
            fileSystem: ReadOnlyFileSystem(seed: [a: "# A"]),
            dialogs: dialogs,
            settings: isolatedSettings(),
            favorites: isolatedFavorites()
        )
        app.openFile(a)
        app.selectedContent = "# Edited"
        var closed = false

        _ = app.windowShouldClose(isTerminating: false) { closed = true }
        app.savePendingTabsAndClose()

        XCTAssertFalse(closed)
        XCTAssertEqual(app.tabs.count, 1)
        XCTAssertEqual(dialogs.errorCount, 1)
    }

    func testNeverPromptsWhileQuitting() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"

        XCTAssertTrue(app.windowShouldClose(isTerminating: true) {})
        XCTAssertFalse(app.showCloseTabAlert)
    }

    func testSurplusRestoreWindowNeverPrompts() {
        let app = makeApp()
        app.openFile(a)
        app.selectedContent = "# Edited"
        app.closeWindowRequested = true

        XCTAssertTrue(app.windowShouldClose(isTerminating: false) {})
        XCTAssertFalse(app.showCloseTabAlert)
    }

    // MARK: - WindowCloseGuard

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        return window
    }

    func testGuardWrapsTheOriginalDelegate() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original

        WindowCloseGuard.install(on: window) { true }

        XCTAssertTrue(window.delegate is WindowCloseGuard)
        XCTAssertNotNil(WindowCloseGuard.installed(on: window))
    }

    func testGuardForwardsOtherDelegateMessages() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        WindowCloseGuard.install(on: window) { true }
        let delegate = window.delegate as! NSObject

        XCTAssertTrue(delegate.responds(to: #selector(NSWindowDelegate.windowDidResize(_:))))
        XCTAssertFalse(delegate.responds(to: #selector(NSWindowDelegate.windowDidMove(_:))))
        _ = delegate.perform(#selector(NSWindowDelegate.windowDidResize(_:)), with: Notification(name: NSWindow.didResizeNotification))
        XCTAssertEqual(original.resizeCalls, 1)
    }

    func testGuardBlocksCloseWithoutAskingTheOriginal() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        WindowCloseGuard.install(on: window) { false }

        XCTAssertEqual(window.delegate?.windowShouldClose?(window), false)
        XCTAssertEqual(original.shouldCloseCalls, 0)
    }

    func testGuardDefersToTheOriginalWhenAllowed() {
        let window = makeWindow()
        let original = RecordingDelegate()
        original.shouldCloseResult = false
        window.delegate = original
        WindowCloseGuard.install(on: window) { true }

        XCTAssertEqual(window.delegate?.windowShouldClose?(window), false)
        XCTAssertEqual(original.shouldCloseCalls, 1)
    }

    func testInstallingTwiceKeepsTheOriginal() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        WindowCloseGuard.install(on: window) { false }
        WindowCloseGuard.install(on: window) { true }

        XCTAssertEqual(window.delegate?.windowShouldClose?(window), true)
        XCTAssertEqual(original.shouldCloseCalls, 1, "The second guard wraps the original, not the first guard")
    }

    func testGuardKeepsTheOriginalAliveWhileInstalled() {
        let window = makeWindow()
        weak var weakOriginal: RecordingDelegate?
        autoreleasepool {
            let original = RecordingDelegate()
            weakOriginal = original
            window.delegate = original
            WindowCloseGuard.install(on: window) { true }
        }

        XCTAssertNotNil(weakOriginal, "Released originals made forwarded messages crash")
        // A forwarded notification still reaches it.
        NotificationCenter.default.post(name: NSWindow.didResizeNotification, object: window)
        XCTAssertEqual(weakOriginal?.resizeCalls, 1)
    }

    func testWillCloseForwardsThenHandsTheOriginalBack() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        WindowCloseGuard.install(on: window) { true }

        window.close()

        XCTAssertEqual(original.willCloseCalls, 1)
        XCTAssertTrue(window.delegate === original)
        XCTAssertNil(WindowCloseGuard.installed(on: window))
    }

    func testGuardWithoutAnOriginalDelegateAllowsClose() {
        let window = makeWindow()
        WindowCloseGuard.install(on: window) { true }

        XCTAssertEqual(window.delegate?.windowShouldClose?(window), true)
    }
}
