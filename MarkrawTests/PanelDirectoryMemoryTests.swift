// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class PanelDirectoryMemoryTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "PanelDirectoryMemoryTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    /// Memory whose existence check always passes (so stored paths round-trip).
    private func memory(exists: @escaping (String) -> Bool = { _ in true }) -> PanelDirectoryMemory {
        PanelDirectoryMemory(defaults: defaults, directoryExists: exists)
    }

    func testUnsetBucketReturnsNil() {
        XCTAssertNil(memory().directory(for: .open))
        XCTAssertNil(memory().directory(for: .save))
    }

    func testRemembersContainingDirectoryOfAFile() {
        let mem = memory()
        mem.remember(URL(fileURLWithPath: "/Users/me/Docs/notes.md"), for: .open)
        XCTAssertEqual(mem.directory(for: .open), URL(fileURLWithPath: "/Users/me/Docs"))
    }

    func testOpenAndSaveBucketsAreIndependent() {
        let mem = memory()
        mem.remember(URL(fileURLWithPath: "/a/open/file.md"), for: .open)
        mem.remember(URL(fileURLWithPath: "/b/export/out.pdf"), for: .save)

        XCTAssertEqual(mem.directory(for: .open), URL(fileURLWithPath: "/a/open"))
        XCTAssertEqual(mem.directory(for: .save), URL(fileURLWithPath: "/b/export"))
    }

    func testMissingDirectoryIsIgnored() {
        // Stored, but the directory no longer exists → fall back to nil so the
        // panel uses its default rather than pointing at a dead path.
        let mem = memory(exists: { _ in false })
        mem.remember(URL(fileURLWithPath: "/gone/file.md"), for: .save)
        XCTAssertNil(mem.directory(for: .save))
    }

    func testPersistsAcrossInstances() {
        memory().remember(URL(fileURLWithPath: "/x/y/z.md"), for: .save)
        // A fresh instance over the same defaults still sees it.
        XCTAssertEqual(memory().directory(for: .save), URL(fileURLWithPath: "/x/y"))
    }
}
