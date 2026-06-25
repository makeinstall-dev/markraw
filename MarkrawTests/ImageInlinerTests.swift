// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class ImageInlinerTests: XCTestCase {

    private let baseDir = URL(fileURLWithPath: "/v/docs")

    /// A 1x1 PNG's bytes are irrelevant to the test; any bytes round-trip.
    private let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x01, 0x02, 0x03])

    private func fs(_ files: [URL: Data]) -> InMemoryFileSystem {
        InMemoryFileSystem(dataFiles: files)
    }

    func testInlinesLocalMarkdownImage() {
        let img = baseDir.appendingPathComponent("pic.png")
        let md = "Before\n\n![alt](pic.png)\n\nAfter"
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([img: pngBytes]))

        XCTAssertTrue(out.contains("![alt](data:image/png;base64,\(pngBytes.base64EncodedString()))"))
        XCTAssertFalse(out.contains("(pic.png)"))
        XCTAssertTrue(out.contains("Before"))
        XCTAssertTrue(out.contains("After"))
    }

    func testInlinesRawHTMLImage() {
        let img = baseDir.appendingPathComponent("logo.png")
        let md = #"<img src="logo.png" alt="x">"#
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([img: pngBytes]))

        XCTAssertTrue(out.contains("data:image/png;base64,"))
        XCTAssertFalse(out.contains("\"logo.png\""))
    }

    func testPreservesImageTitle() {
        let img = baseDir.appendingPathComponent("pic.png")
        let md = #"![alt](pic.png "A title")"#
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([img: pngBytes]))

        XCTAssertTrue(out.contains("data:image/png;base64,"))
        XCTAssertTrue(out.contains("\"A title\")"), "the title must be kept")
    }

    func testLeavesRemoteImageUntouched() {
        let md = "![alt](https://example.com/pic.png)"
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([:]))
        XCTAssertEqual(out, md)
    }

    func testLeavesExistingDataURIUntouched() {
        let md = "![alt](data:image/png;base64,AAAA)"
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([:]))
        XCTAssertEqual(out, md)
    }

    func testLeavesMissingFileUntouched() {
        let md = "![alt](missing.png)"
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([:]))
        XCTAssertEqual(out, md)
    }

    func testLeavesUnknownExtensionUntouched() {
        let bin = baseDir.appendingPathComponent("data.bin")
        let md = "![alt](data.bin)"
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([bin: pngBytes]))
        XCTAssertEqual(out, md)
    }

    func testResolvesPercentEncodedPath() {
        let img = baseDir.appendingPathComponent("my pic.png")
        let md = "![alt](my%20pic.png)"
        let out = ImageInliner.inlineImages(in: md, baseDirectory: baseDir, fileSystem: fs([img: pngBytes]))
        XCTAssertTrue(out.contains("data:image/png;base64,"))
    }
}
