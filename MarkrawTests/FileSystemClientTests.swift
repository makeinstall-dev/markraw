// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FileSystemClientTests: XCTestCase {

    func testInMemoryWriteThenRead() throws {
        let fs = InMemoryFileSystem()
        let url = URL(fileURLWithPath: "/docs/a.md")
        try fs.write("hello", to: url)
        XCTAssertEqual(try fs.read(url), "hello")
        XCTAssertTrue(fs.fileExists(url))
    }

    func testInMemoryReadMissingThrows() {
        let fs = InMemoryFileSystem()
        XCTAssertThrowsError(try fs.read(URL(fileURLWithPath: "/missing.md")))
    }

    func testInMemorySeededFiles() throws {
        let url = URL(fileURLWithPath: "/seed.md")
        let fs = InMemoryFileSystem(files: [url: "# Seed"])
        XCTAssertEqual(try fs.read(url), "# Seed")
        XCTAssertTrue(fs.fileExists(url))
    }

    func testInMemoryCreateDirectory() throws {
        let fs = InMemoryFileSystem()
        let dir = URL(fileURLWithPath: "/new-dir")
        XCTAssertFalse(fs.fileExists(dir))
        try fs.createDirectory(dir)
        XCTAssertTrue(fs.fileExists(dir))
    }

    func testInMemoryWriteOverwrites() throws {
        let fs = InMemoryFileSystem()
        let url = URL(fileURLWithPath: "/a.md")
        try fs.write("first", to: url)
        try fs.write("second", to: url)
        XCTAssertEqual(try fs.read(url), "second")
    }

    // MARK: - move

    func testInMemoryMoveFile() throws {
        let fs = InMemoryFileSystem()
        let src = URL(fileURLWithPath: "/a.md")
        let dst = URL(fileURLWithPath: "/b.md")
        try fs.write("hello", to: src)

        try fs.move(src, to: dst)

        XCTAssertFalse(fs.fileExists(src))
        XCTAssertTrue(fs.fileExists(dst))
        XCTAssertEqual(try fs.read(dst), "hello")
    }

    func testInMemoryMoveOnMissingSourceThrows() {
        let fs = InMemoryFileSystem()
        XCTAssertThrowsError(try fs.move(URL(fileURLWithPath: "/missing.md"),
                                         to: URL(fileURLWithPath: "/b.md")))
    }

    func testInMemoryMoveOnExistingDestinationThrows() throws {
        let fs = InMemoryFileSystem()
        let src = URL(fileURLWithPath: "/a.md")
        let dst = URL(fileURLWithPath: "/b.md")
        try fs.write("src", to: src)
        try fs.write("dst", to: dst)

        XCTAssertThrowsError(try fs.move(src, to: dst))
        // Both files survive untouched
        XCTAssertEqual(try fs.read(src), "src")
        XCTAssertEqual(try fs.read(dst), "dst")
    }
}
