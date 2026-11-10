// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class WindowManagerTests: XCTestCase {

    // `AppState.handleOpen` checks the real filesystem (it needs the is-directory
    // bit), so the open-routing tests use real temp files.
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("WindowManagerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func tempFile(_ name: String) -> URL {
        let url = tempDir.appendingPathComponent(name)
        try? "# Doc".write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Registry (no disk needed)

    func testRegisterAddsStateAndMakesItActive() {
        let manager = WindowManager()
        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
        manager.register(a)

        XCTAssertEqual(manager.states.count, 1)
        XCTAssertTrue(manager.activeState === a)
    }

    func testRegisterIsIdempotent() {
        let manager = WindowManager()
        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
        manager.register(a)
        manager.register(a)
        XCTAssertEqual(manager.states.count, 1)
    }

    func testUnregisterRemovesAndFallsBackToLast() {
        let manager = WindowManager()
        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites()); let b = AppState(favorites: isolatedFavorites())
        manager.register(a)
        manager.register(b)        // active = b
        manager.unregister(b)

        XCTAssertEqual(manager.states.count, 1)
        XCTAssertTrue(manager.activeState === a, "active should fall back to the remaining window")
    }

    func testSetActiveTracksKeyWindow() {
        let manager = WindowManager()
        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites()); let b = AppState(favorites: isolatedFavorites())
        manager.register(a)
        manager.register(b)
        manager.setActive(a)
        XCTAssertTrue(manager.activeState === a)
    }

    // MARK: - Open routing (real temp files)

    func testOpenRoutesToActiveWindow() {
        let url = tempFile("doc.md")
        let manager = WindowManager()
        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
        manager.register(a)

        manager.open(url)

        XCTAssertEqual(a.tabs.count, 1)
        XCTAssertEqual(a.selectedFileURL, url)
    }

    func testOpenWithNoWindowQueuesUntilRegister() {
        let url = tempFile("doc.md")
        let manager = WindowManager()
        manager.open(url)          // no window yet — queued

        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
        manager.register(a)        // flushes the queued open into the first window

        XCTAssertEqual(a.tabs.count, 1)
        XCTAssertEqual(a.selectedFileURL, url)
    }

    func testQueuedOpenFlushesOnlyOnce() {
        let url = tempFile("doc.md")
        let manager = WindowManager()
        manager.open(url)

        let a = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
        manager.register(a)
        let b = AppState(settings: isolatedSettings(), favorites: isolatedFavorites())
        manager.register(b)        // must NOT receive the already-flushed open

        XCTAssertEqual(a.tabs.count, 1)
        XCTAssertEqual(b.tabs.count, 0, "a queued open should flush to exactly one window")
    }
}
