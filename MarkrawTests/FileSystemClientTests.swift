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
}
