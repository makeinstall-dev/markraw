// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import Combine
@testable import Markraw

@MainActor
final class WorkspaceStoreTests: XCTestCase {

    private var tempRoot: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var settings: SettingsStore!
    private var store: WorkspaceStore!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkspaceStoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        tempRoot = base.resolvingSymlinksInPath()

        suiteName = "WorkspaceStoreTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        settings = SettingsStore(defaults: defaults)
        store = WorkspaceStore(settings: settings)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: tempRoot)
    }

    @discardableResult
    private func write(_ relativePath: String, _ contents: String = "# T") throws -> URL {
        let url = tempRoot.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testAddFolderScansMarkdown() throws {
        try write("a.md"); try write("b.md"); try write("README.md")
        let files = store.addFolder(tempRoot)
        XCTAssertEqual(store.openFolders.count, 1)
        XCTAssertEqual(files.count, 3)
    }

    func testAddFolderAlreadyOpenIsNoop() throws {
        try write("a.md")
        store.addFolder(tempRoot)
        let secondCall = store.addFolder(tempRoot)
        XCTAssertEqual(store.openFolders.count, 1)
        XCTAssertTrue(secondCall.isEmpty)
    }

    func testRescanAllPicksUpNewFile() async throws {
        try write("a.md")
        store.addFolder(tempRoot)
        let before = store.openFolders[0].files.count
        try write("b.md")
        await store.rescanAll().value
        XCTAssertGreaterThan(store.openFolders[0].files.count, before)
    }

    func testRescanFolderPicksUpNewFile() async throws {
        try write("a.md")
        store.addFolder(tempRoot)
        try write("b.md")
        await store.rescanFolder(store.openFolders[0]).value
        XCTAssertEqual(store.openFolders[0].files.count, 2)
    }

    func testRescanResultForRemovedFolderIsDropped() async throws {
        try write("a.md")
        store.addFolder(tempRoot)
        let task = store.rescanAll()
        store.removeFolder(store.openFolders[0])
        await task.value
        XCTAssertTrue(store.openFolders.isEmpty, "a rescan must not resurrect a removed folder")
    }

    func testOverlappingRescansNewestWins() async throws {
        try write("a.md")
        store.addFolder(tempRoot)
        let first = store.rescanAll()
        try write("b.md")
        let second = store.rescanAll()
        await first.value
        await second.value
        XCTAssertEqual(store.openFolders[0].files.count, 2)
    }

    func testRescanAllPublishesExactlyOnce() async throws {
        try write("root1/a.md")
        try write("root2/b.md")
        store.addFolder(tempRoot.appendingPathComponent("root1"))
        store.addFolder(tempRoot.appendingPathComponent("root2"))

        var publishCount = 0
        let sink = store.objectWillChange.sink { _ in publishCount += 1 }
        defer { sink.cancel() }

        await store.rescanAll().value
        XCTAssertEqual(publishCount, 1, "a rescan of N folders must publish a single update")
    }

    func testRemoveFolder() throws {
        try write("a.md")
        store.addFolder(tempRoot)
        store.removeFolder(store.openFolders[0])
        XCTAssertTrue(store.openFolders.isEmpty)
    }

    /// Create empty subdirectories and open each as a root folder.
    private func addFolders(named names: [String]) throws {
        for name in names {
            let dir = tempRoot.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            store.addFolder(dir)
        }
    }

    func testMoveFolderForward() throws {
        try addFolders(named: ["a", "b", "c"])
        store.moveFolder(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(store.openFolders.map(\.name), ["b", "c", "a"])
    }

    func testMoveFolderBackward() throws {
        try addFolders(named: ["a", "b", "c"])
        store.moveFolder(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(store.openFolders.map(\.name), ["c", "a", "b"])
    }

    func testMoveFolderUpAndDown() throws {
        try addFolders(named: ["a", "b", "c"])
        store.moveFolderUp(store.openFolders[2])      // c up
        XCTAssertEqual(store.openFolders.map(\.name), ["a", "c", "b"])
        store.moveFolderDown(store.openFolders[0])    // a down
        XCTAssertEqual(store.openFolders.map(\.name), ["c", "a", "b"])
    }

    func testMoveFolderUpAtTopAndDownAtBottomAreNoops() throws {
        try addFolders(named: ["a", "b"])
        store.moveFolderUp(store.openFolders[0])
        store.moveFolderDown(store.openFolders[1])
        XCTAssertEqual(store.openFolders.map(\.name), ["a", "b"])
    }

    func testMoveFolderOrderSurvivesRescan() async throws {
        try addFolders(named: ["a", "b"])
        store.moveFolder(fromOffsets: IndexSet(integer: 1), toOffset: 0)
        await store.rescanAll().value
        XCTAssertEqual(store.openFolders.map(\.name), ["b", "a"])
    }

    func testStandaloneFilesDedup() {
        let url = URL(fileURLWithPath: "/x/a.md")
        store.addStandaloneFile(url)
        store.addStandaloneFile(url)
        XCTAssertEqual(store.standaloneFiles.count, 1)
    }

    func testRemoveStandaloneMatchingURL() {
        let url = URL(fileURLWithPath: "/x/a.md")
        store.addStandaloneFile(url)
        store.removeStandaloneFile(matching: url)
        XCTAssertTrue(store.standaloneFiles.isEmpty)
    }

    func testIsTracked() throws {
        try write("a.md")
        store.addFolder(tempRoot)
        let scannedURL = store.openFolders[0].files[0].url
        XCTAssertTrue(store.isTracked(scannedURL))
        XCTAssertFalse(store.isTracked(URL(fileURLWithPath: "/nope.md")))

        let standalone = URL(fileURLWithPath: "/x/s.md")
        store.addStandaloneFile(standalone)
        XCTAssertTrue(store.isTracked(standalone))
    }

    func testExcludedFolderIsSkipped() throws {
        try write("keep.md")
        try write("node_modules/pkg/dep.md")
        store.addFolder(tempRoot)
        let paths = store.openFolders[0].files.map { $0.url.path }
        XCTAssertTrue(paths.contains { $0.hasSuffix("keep.md") })
        XCTAssertFalse(paths.contains { $0.contains("node_modules") })
    }

    func testShowAllFilesIncludesNonMarkdown() throws {
        settings.showAllFiles = true
        try write("doc.md")
        try write("notes.txt", "plain")
        store.addFolder(tempRoot)
        let names = store.openFolders[0].files.map { $0.url.lastPathComponent }
        XCTAssertTrue(names.contains("notes.txt"))
    }
}
