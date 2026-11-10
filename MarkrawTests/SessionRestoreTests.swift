// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Session persistence: the snapshot store, per-window capture/restore, and
/// the multi-window restore + file-open routing in `WindowManager`.
@MainActor
final class SessionRestoreTests: XCTestCase {

    private func isolatedDefaults() -> UserDefaults {
        let name = "SessionRestoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    private let root = URL(fileURLWithPath: "/session-tests")
    private func url(_ path: String) -> URL { root.appendingPathComponent(path) }

    /// A file system with the given files (and the folder `docs/`).
    private func fs(_ files: [String]) -> InMemoryFileSystem {
        InMemoryFileSystem(files: Dictionary(uniqueKeysWithValues: files.map { (url($0), "# \($0)") }),
                           directories: [url("docs")])
    }

    private func makeState(_ fs: FileSystemClient) -> AppState {
        AppState(fileSystem: fs, settings: SettingsStore(defaults: isolatedDefaults()), favorites: isolatedFavorites())
    }

    private func manager(enabled: Bool = true) -> (WindowManager, SessionStore, SettingsStore) {
        let defaults = isolatedDefaults()
        let session = SessionStore(defaults: defaults)
        let settings = SettingsStore(defaults: defaults)
        settings.reopenWindowsAtLaunch = enabled
        let manager = WindowManager(session: session, settings: settings)
        manager.saveDelay = 0
        return (manager, session, settings)
    }

    private func window(tabs: [String], active: String? = nil, folders: [String] = [],
                        standalone: [String] = [], mode: ViewMode = .preview) -> WindowSnapshot {
        WindowSnapshot(folders: folders.map { url($0).sessionPath },
                       standaloneFiles: standalone.map { url($0).sessionPath },
                       tabs: tabs.map { url($0).sessionPath },
                       activeTab: active.map { url($0).sessionPath },
                       viewMode: mode.rawValue)
    }

    private func waitUntil(_ condition: @escaping () -> Bool, timeout: TimeInterval = 3) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(condition(), "condition not met in time")
    }

    // The test host is the app itself: its windows must not touch the
    // user's real session (UserDefaults.standard).
    func testTestHostDoesNotPersistTheSession() {
        XCTAssertFalse(WindowManager.shared.restoresSession)
    }

    // MARK: - Store

    func testSnapshotRoundTripsThroughTheStore() {
        let store = SessionStore(defaults: isolatedDefaults())
        XCTAssertNil(store.load())
        let snapshot = SessionSnapshot(windows: [
            window(tabs: ["a.md", "b.md"], active: "b.md", folders: ["docs"], standalone: ["a.md"], mode: .split),
            WindowSnapshot(sidebarPanel: SidebarPanel.favorites.rawValue, sidebarVisible: false),
        ])
        store.save(snapshot)
        XCTAssertEqual(store.load(), snapshot)
        store.clear()
        XCTAssertNil(store.load())
    }

    func testCorruptSnapshotLoadsAsNone() {
        let defaults = isolatedDefaults()
        defaults.set(Data("not json".utf8), forKey: SessionStore.key)
        XCTAssertNil(SessionStore(defaults: defaults).load())
    }

    func testSettingDefaultsToOn() {
        let settings = SettingsStore(defaults: isolatedDefaults())
        XCTAssertTrue(settings.reopenWindowsAtLaunch)
        settings.reopenWindowsAtLaunch = false
        XCTAssertFalse(settings.reopenWindowsAtLaunch)
    }

    // MARK: - Per-window capture / restore

    func testWindowSnapshotRoundTripsThroughAppState() {
        let files = fs(["a.md", "b.md", "docs/c.md"])
        let a = makeState(files)
        a.openFile(url("a.md"))
        a.openFile(url("b.md"))
        a.openInTab(url("docs/c.md"))
        a.selectTab(a.tabs[1])
        a.viewMode = .split
        a.activeSidebarPanel = .favorites
        a.isSidebarVisible = false
        let snapshot = a.sessionSnapshot()
        XCTAssertEqual(snapshot.tabs, ["a.md", "b.md", "docs/c.md"].map { url($0).sessionPath })
        XCTAssertEqual(snapshot.activeTab, url("b.md").sessionPath)
        XCTAssertEqual(snapshot.standaloneFiles, ["a.md", "b.md"].map { url($0).sessionPath })

        let b = makeState(files)
        XCTAssertEqual(b.restore(from: snapshot), 0)
        XCTAssertEqual(b.sessionSnapshot(), snapshot)
        XCTAssertEqual(b.selectedFileURL, url("b.md"))
        XCTAssertEqual(b.selectedContent, "# b.md")
    }

    func testRestoreSkipsMissingItemsSilently() {
        let state = makeState(fs(["a.md", "b.md"]))
        let skipped = state.restore(from: window(tabs: ["a.md", "gone.md", "b.md"], active: "gone.md",
                                                 folders: ["no-such-folder"], standalone: ["gone.md", "a.md"]))
        XCTAssertEqual(skipped, 3)
        XCTAssertEqual(state.tabs.map(\.fileURL), [url("a.md"), url("b.md")])
        XCTAssertEqual(state.workspace.standaloneFiles.map(\.url), [url("a.md")])
        XCTAssertTrue(state.openFolders.isEmpty)
        // The saved active tab is gone: the last restored one stays active.
        XCTAssertEqual(state.selectedFileURL, url("b.md"))
    }

    func testRestoreWithoutTabsFallsBackToPreview() {
        let state = makeState(fs([]))
        state.restore(from: window(tabs: ["gone.md"], mode: .edit))
        XCTAssertTrue(state.tabs.isEmpty)
        XCTAssertEqual(state.viewMode, .preview)
    }

    // Restoring a folder must not auto-open its README (as openFolder does):
    // the saved tabs win.
    func testRestoredFolderKeepsSavedTabsInsteadOfInitialFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("session-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try "# readme".write(to: dir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        try "# notes".write(to: dir.appendingPathComponent("notes.md"), atomically: true, encoding: .utf8)
        let notes = dir.appendingPathComponent("notes.md")

        let state = AppState(settings: SettingsStore(defaults: isolatedDefaults()), favorites: isolatedFavorites())
        state.restore(from: WindowSnapshot(folders: [dir.sessionPath], tabs: [notes.sessionPath],
                                           activeTab: notes.sessionPath))
        XCTAssertEqual(state.openFolders.map(\.url.sessionPath), [dir.sessionPath])
        XCTAssertEqual(state.openFolders.first?.files.count, 2)
        XCTAssertEqual(state.tabs.map(\.fileURL.sessionPath), [notes.sessionPath])
        XCTAssertTrue(state.workspace.isInAnyFolder(state.tabs[0].fileURL),
                      "a restored tab must match the scanned file so the sidebar selects it")
    }

    // MARK: - WindowManager: saving

    func testSnapshotOrdersWindowsWithTheFrontOneLast() {
        let (manager, _, _) = manager()
        let files = fs(["a.md", "b.md", "c.md"])
        let states = ["a.md", "b.md", "c.md"].map { name -> AppState in
            let s = makeState(files)
            s.openFile(url(name))
            return s
        }
        states.forEach { manager.register($0) }
        manager.setActive(states[0])
        let tabs = manager.currentSnapshot().windows.map { $0.tabs }
        XCTAssertEqual(tabs, [["b.md"], ["c.md"], ["a.md"]].map { $0.map { url($0).sessionPath } })
    }

    func testChangesAreSavedAndQuitFreezesTheSession() async throws {
        let (manager, session, _) = manager()
        let state = makeState(fs(["a.md"]))
        manager.register(state)
        state.openFile(url("a.md"))
        try await waitUntil { session.load()?.windows.first?.tabs == [self.url("a.md").sessionPath] }

        manager.prepareForTermination()
        manager.unregister(state) // windows closing during quit
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(session.load()?.windows.count, 1, "closing windows at quit must not erase the session")
    }

    func testClosingAWindowDropsItFromTheSession() async throws {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md"])
        let a = makeState(files), b = makeState(files)
        manager.register(a); manager.register(b)
        a.openFile(url("a.md")); b.openFile(url("b.md"))
        try await waitUntil { session.load()?.windows.count == 2 }
        manager.unregister(b)
        try await waitUntil { session.load()?.windows.count == 1 }
    }

    // MARK: - WindowManager: restoring

    /// Simulates SwiftUI: `openWindow` creates a window, whose view registers
    /// its fresh AppState on appear.
    private func installOpenWindow(_ manager: WindowManager, _ files: FileSystemClient) -> () -> Int {
        var opened = 0
        manager.openWindow = { [unowned self] in
            opened += 1
            let state = self.makeState(files)
            DispatchQueue.main.async { manager.register(state, requested: true) }
        }
        return { opened }
    }

    func testRestoresEveryWindowInOrder() async throws {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md", "c.md"])
        let saved = SessionSnapshot(windows: [window(tabs: ["a.md"], active: "a.md"),
                                              window(tabs: ["b.md", "c.md"], active: "b.md", mode: .split),
                                              window(tabs: ["c.md"], active: "c.md")])
        session.save(saved)
        let opened = installOpenWindow(manager, files)

        manager.register(makeState(files)) // the window SwiftUI opens at launch
        XCTAssertTrue(manager.isRestoring)
        try await waitUntil { !manager.isRestoring }
        XCTAssertEqual(opened(), 2)
        XCTAssertEqual(manager.states.map { $0.sessionSnapshot() }, saved.windows)
        XCTAssertTrue(manager.activeState === manager.states.last, "the saved front window ends up in front")
        // Once done, the restored session is what gets saved.
        manager.saveSession()
        XCTAssertEqual(session.load(), saved)
    }

    // Windows the system opens on its own at launch take their share of the
    // saved windows; only the rest are opened, so nothing is duplicated.
    func testWindowsAlreadyOpeningAreNotDuplicated() async throws {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md", "c.md"])
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["b.md"]), window(tabs: ["c.md"])]))
        let opened = installOpenWindow(manager, files)

        manager.register(makeState(files))
        manager.register(makeState(files)) // same tick
        try await waitUntil { !manager.isRestoring }
        XCTAssertEqual(opened(), 1)
        XCTAssertEqual(manager.states.count, 3)
        XCTAssertEqual(manager.states.flatMap { $0.tabs.map(\.fileURL) }, [url("a.md"), url("b.md"), url("c.md")])
    }

    func testSettingOffSkipsRestoreAndForgetsTheSession() async throws {
        let (manager, session, _) = manager(enabled: false)
        let files = fs(["a.md"])
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["a.md"])]))
        let opened = installOpenWindow(manager, files)

        let state = makeState(files)
        manager.register(state)
        XCTAssertFalse(manager.isRestoring)
        XCTAssertTrue(state.tabs.isEmpty)
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(opened(), 0)
        manager.saveSession()
        XCTAssertNil(session.load(), "with the setting off, no session is kept")
    }

    func testNoSavedSessionOpensNothing() async throws {
        let (manager, _, _) = manager()
        let opened = installOpenWindow(manager, fs([]))
        let state = makeState(fs([]))
        manager.register(state)
        XCTAssertFalse(manager.isRestoring)
        XCTAssertEqual(opened(), 0)
        XCTAssertTrue(state.tabs.isEmpty)
    }

    // SwiftUI can disappear/reappear a window's view (it does so to the
    // launch window when the app is launched to open a file): the state
    // re-registers, but must not take a second saved window.
    func testReappearingWindowDoesNotTakeAnotherSavedWindow() async throws {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md"])
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["b.md"])]))
        let opened = installOpenWindow(manager, files)

        let first = makeState(files)
        manager.register(first)
        manager.unregister(first)
        manager.register(first)
        try await waitUntil { !manager.isRestoring }
        XCTAssertEqual(opened(), 1)
        XCTAssertEqual(first.tabs.map(\.fileURL), [url("a.md")])
        XCTAssertEqual(manager.states.count, 2)
        XCTAssertEqual(manager.states.last?.tabs.map(\.fileURL), [url("b.md")])
    }

    // A file that launched the app (Finder double-click, `markraw x.md`)
    // waits for the restore, then opens in the front (restored) window.
    func testFileOpenedAtLaunchGoesToTheFrontWindowAfterRestore() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("session-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let launched = dir.appendingPathComponent("launched.md")
        try "# launched".write(to: launched, atomically: true, encoding: .utf8)

        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md"])
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["b.md"])]))
        _ = installOpenWindow(manager, files)

        manager.open(launched) // arrives before any window exists
        let first = makeState(files)
        manager.register(first)
        XCTAssertEqual(first.tabs.map(\.fileURL), [url("a.md")], "held back while restoring")
        try await waitUntil { !manager.isRestoring }
        let front = try XCTUnwrap(manager.states.last)
        XCTAssertFalse(front === first)
        XCTAssertEqual(front.tabs.map(\.fileURL), [url("b.md"), launched])
        XCTAssertEqual(front.selectedFileURL, launched)
        XCTAssertEqual(first.tabs.map(\.fileURL), [url("a.md")])
    }

    func testFileOpenedAtLaunchWithoutSessionStillOpens() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("session-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let launched = dir.appendingPathComponent("launched.md")
        try "# launched".write(to: launched, atomically: true, encoding: .utf8)

        let (manager, _, _) = manager()
        manager.open(launched)
        let state = makeState(fs([]))
        manager.register(state)
        XCTAssertEqual(state.selectedFileURL, launched)
    }

    // A restore cut short (a window that never arrives, or ⌘Q mid-restore)
    // must not drop the saved windows nobody claimed.
    func testUnclaimedWindowsSurviveATimeout() async throws {
        let (manager, session, _) = manager()
        manager.restoreWindowTimeout = 0.1
        let files = fs(["a.md", "b.md", "c.md"])
        let saved = SessionSnapshot(windows: [window(tabs: ["a.md"], active: "a.md"),
                                              window(tabs: ["b.md"], active: "b.md"),
                                              window(tabs: ["c.md"], active: "c.md")])
        session.save(saved)
        var requests = 0
        manager.openWindow = { requests += 1 } // the windows arrive late (below)
        let first = makeState(files)
        manager.register(first)
        try await waitUntil { !manager.isRestoring }
        XCTAssertEqual(requests, 1)

        manager.saveSession()
        XCTAssertEqual(session.load()?.windows, [saved.windows[1], saved.windows[2], saved.windows[0]],
                       "unclaimed windows are kept, the open (front) one last")

        // The late window still takes its saved window.
        let late = makeState(files)
        manager.register(late, requested: true)
        XCTAssertEqual(late.tabs.map(\.fileURL), [url("b.md")])
        manager.saveSession()
        XCTAssertEqual(session.load()?.windows.count, 3)
        XCTAssertEqual(session.load()?.windows.first, saved.windows[2])
    }

    func testQuitDuringRestoreKeepsTheWholeSession() {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md"])
        let saved = SessionSnapshot(windows: [window(tabs: ["a.md"], active: "a.md"),
                                              window(tabs: ["b.md"], active: "b.md")])
        session.save(saved)
        manager.openWindow = {}
        manager.register(makeState(files))
        XCTAssertTrue(manager.isRestoring)
        manager.prepareForTermination()
        XCTAssertEqual(session.load()?.windows, [saved.windows[1], saved.windows[0]])
    }

    // A system-opened window (e.g. the document-open window of a Finder
    // launch) can claim the saved window a requested one was opened for, and
    // the requested one can arrive after the restore ended: it's closed, not
    // left blank.
    func testRequestedWindowArrivingAfterOthersClaimedEverythingIsClosed() async throws {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md"])
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["b.md"])]))
        var requests = 0
        manager.openWindow = { requests += 1 }

        let a = makeState(files)
        manager.register(a)                       // takes s0, asks for a window
        try await waitUntil { requests == 1 }     // openWindow() fired
        XCTAssertEqual(manager.windowsRequested, 1)
        let b = makeState(files)
        manager.register(b)                       // system window: takes s1
        XCTAssertFalse(manager.isRestoring)
        XCTAssertEqual(b.tabs.map(\.fileURL), [url("b.md")])

        let c = makeState(files)
        manager.register(c, requested: true)      // the requested one, late
        XCTAssertTrue(c.closeWindowRequested)
        XCTAssertTrue(c.tabs.isEmpty)
        XCTAssertEqual(manager.states.count, 2)
        XCTAssertFalse(manager.states.contains { $0 === c })
        XCTAssertEqual(manager.windowsRequested, 0)

        // A window the user opens later is just a new window.
        let d = makeState(files)
        manager.register(d)
        XCTAssertFalse(d.closeWindowRequested)
        XCTAssertEqual(manager.states.count, 3)
    }

    // A restore-group window the restore didn't ask for (macOS restoring one
    // it saved earlier, say) is an ordinary window: kept, and it doesn't
    // claim a saved window or get closed.
    func testUnrequestedRestoreWindowIsKeptAndClaimsNothing() async throws {
        let (manager, session, _) = manager()
        let files = fs(["a.md", "b.md"])
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["b.md"])]))
        let opened = installOpenWindow(manager, files)
        manager.register(makeState(files))
        try await waitUntil { !manager.isRestoring }
        XCTAssertEqual(opened(), 1)
        XCTAssertEqual(manager.windowsRequested, 0)

        let stray = makeState(files)
        stray.openFile(url("a.md"))
        manager.register(stray, requested: true)
        XCTAssertFalse(stray.closeWindowRequested)
        XCTAssertTrue(manager.states.contains { $0 === stray })
        XCTAssertEqual(stray.tabs.map(\.fileURL), [url("a.md")], "its content is left alone")
        XCTAssertEqual(manager.states.count, 3)
    }

    // If a requested window never shows up, the restore gives up instead of
    // holding launch-opened files forever.
    func testRestoreTimesOutWhenAWindowNeverArrives() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("session-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let launched = dir.appendingPathComponent("launched.md")
        try "# launched".write(to: launched, atomically: true, encoding: .utf8)

        let (manager, session, _) = manager()
        manager.restoreWindowTimeout = 0.1
        session.save(SessionSnapshot(windows: [window(tabs: ["a.md"]), window(tabs: ["b.md"])]))
        manager.openWindow = {} // never produces a window
        manager.open(launched)
        let state = makeState(fs(["a.md", "b.md"]))
        manager.register(state)
        try await waitUntil { !manager.isRestoring }
        XCTAssertEqual(state.tabs.map(\.fileURL), [url("a.md"), launched])
    }
}
