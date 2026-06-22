// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FileSearchServiceTests: XCTestCase {

    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FileSearchServiceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    // MARK: - Helpers

    private func createFile(_ name: String, content: String) throws -> URL {
        let url = tempDir.appendingPathComponent(name)
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func makeFolder(files: [URL]) -> OpenFolder {
        let items = files.map { url in
            MarkdownFileItem(
                url: url,
                relativePath: url.path.replacingOccurrences(of: tempDir.path + "/", with: "")
            )
        }
        return OpenFolder(id: tempDir, url: tempDir, name: tempDir.lastPathComponent, files: items)
    }

    // MARK: - Basic search

    func testFindsMatchInSingleFile() throws {
        let url = try createFile("test.md", content: "Hello world\nThis is a test\nGoodbye world")
        let folder = makeFolder(files: [url])

        let service = FileSearchService()
        let expectation = XCTestExpectation(description: "Search completes")

        service.search(query: "world", folders: [folder], standaloneFiles: [], excludedFolders: [])

        // Wait for async search
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        XCTAssertEqual(service.results.count, 1)
        XCTAssertEqual(service.results[0].matches.count, 2) // "world" appears on 2 lines
        XCTAssertEqual(service.results[0].matches[0].lineNumber, 1)
        XCTAssertEqual(service.results[0].matches[1].lineNumber, 3)
    }

    // MARK: - Case insensitive

    func testCaseInsensitiveSearch() throws {
        let url = try createFile("test.md", content: "Hello World\nhello world\nHELLO WORLD")
        let folder = makeFolder(files: [url])

        let service = FileSearchService()
        let expectation = XCTestExpectation(description: "Search completes")

        service.search(query: "hello", folders: [folder], standaloneFiles: [], excludedFolders: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        XCTAssertEqual(service.results.count, 1)
        XCTAssertEqual(service.results[0].matches.count, 3)
    }

    // MARK: - Multiple files

    func testSearchAcrossMultipleFiles() throws {
        let url1 = try createFile("a.md", content: "apple orange\nbanana")
        let url2 = try createFile("b.md", content: "cherry\napple pie")
        let url3 = try createFile("c.md", content: "no match here")
        let folder = makeFolder(files: [url1, url2, url3])

        let service = FileSearchService()
        let expectation = XCTestExpectation(description: "Search completes")

        service.search(query: "apple", folders: [folder], standaloneFiles: [], excludedFolders: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        XCTAssertEqual(service.results.count, 2)
        let fileNames = Set(service.results.map { $0.fileName })
        XCTAssertTrue(fileNames.contains("a.md"))
        XCTAssertTrue(fileNames.contains("b.md"))
    }

    // MARK: - No results

    func testNoResults() throws {
        let url = try createFile("test.md", content: "Hello world")
        let folder = makeFolder(files: [url])

        let service = FileSearchService()
        let expectation = XCTestExpectation(description: "Search completes")

        service.search(query: "zzzzz", folders: [folder], standaloneFiles: [], excludedFolders: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        XCTAssertTrue(service.results.isEmpty)
    }

    // MARK: - Empty query clears results

    func testEmptyQueryClearsResults() throws {
        let url = try createFile("test.md", content: "Hello world")
        let folder = makeFolder(files: [url])

        let service = FileSearchService()

        // First search
        let expectation1 = XCTestExpectation(description: "First search completes")
        service.search(query: "world", folders: [folder], standaloneFiles: [], excludedFolders: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { expectation1.fulfill() }
        wait(for: [expectation1], timeout: 5.0)
        XCTAssertEqual(service.results.count, 1)

        // Empty query
        service.search(query: "", folders: [folder], standaloneFiles: [], excludedFolders: [])
        XCTAssertTrue(service.results.isEmpty)
        XCTAssertFalse(service.isSearching)
    }

    // MARK: - Line numbers are correct

    func testLineNumbers() throws {
        let content = """
        Line one
        Line two has target
        Line three
        Line four has target too
        Line five
        """
        let url = try createFile("test.md", content: content)
        let folder = makeFolder(files: [url])

        let service = FileSearchService()
        let expectation = XCTestExpectation(description: "Search completes")

        service.search(query: "target", folders: [folder], standaloneFiles: [], excludedFolders: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        XCTAssertEqual(service.results.count, 1)
        XCTAssertEqual(service.results[0].matches.count, 2)
        XCTAssertEqual(service.results[0].matches[0].lineNumber, 2)
        XCTAssertEqual(service.results[0].matches[1].lineNumber, 4)
    }

    // MARK: - Multiple matches on same line

    func testMultipleOccurrencesOnSameLineCountAsOneMatch() throws {
        let url = try createFile("test.md", content: "hello hello hello")
        let folder = makeFolder(files: [url])

        let service = FileSearchService()
        let expectation = XCTestExpectation(description: "Search completes")

        service.search(query: "hello", folders: [folder], standaloneFiles: [], excludedFolders: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        // FileSearchService reports one match per line (first occurrence), so
        // multiple occurrences on a single line collapse into a single match.
        XCTAssertEqual(service.results.count, 1)
        XCTAssertEqual(service.results[0].matches.count, 1)
    }
}
