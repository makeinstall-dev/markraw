// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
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

    private func candidates(_ urls: [URL]) -> [FileSearchService.Candidate] {
        urls.map { url in
            FileSearchService.Candidate(
                url: url,
                fileName: url.lastPathComponent,
                relativePath: url.path.replacingOccurrences(of: tempDir.path + "/", with: "")
            )
        }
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

    // MARK: - Engine (performSearch, synchronous)

    func testFindsMatchInSingleFile() throws {
        let url = try createFile("test.md", content: "Hello world\nThis is a test\nGoodbye world")

        let results = FileSearchService.performSearch(query: "world", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matches.count, 2) // "world" appears on 2 lines
        XCTAssertEqual(results[0].matches[0].lineNumber, 1)
        XCTAssertEqual(results[0].matches[1].lineNumber, 3)
    }

    func testCaseInsensitiveSearch() throws {
        let url = try createFile("test.md", content: "Hello World\nhello world\nHELLO WORLD")

        let results = FileSearchService.performSearch(query: "hello", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matches.count, 3)
    }

    func testSearchAcrossMultipleFiles() throws {
        let url1 = try createFile("a.md", content: "apple orange\nbanana")
        let url2 = try createFile("b.md", content: "cherry\napple pie")
        let url3 = try createFile("c.md", content: "no match here")

        let results = FileSearchService.performSearch(query: "apple", files: candidates([url1, url2, url3]))

        XCTAssertEqual(results.count, 2)
        let fileNames = Set(results.map { $0.fileName })
        XCTAssertTrue(fileNames.contains("a.md"))
        XCTAssertTrue(fileNames.contains("b.md"))
    }

    func testNoResults() throws {
        let url = try createFile("test.md", content: "Hello world")

        let results = FileSearchService.performSearch(query: "zzzzz", files: candidates([url]))

        XCTAssertTrue(results.isEmpty)
    }

    func testLineNumbers() throws {
        let content = """
        Line one
        Line two has target
        Line three
        Line four has target too
        Line five
        """
        let url = try createFile("test.md", content: content)

        let results = FileSearchService.performSearch(query: "target", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matches.count, 2)
        XCTAssertEqual(results[0].matches[0].lineNumber, 2)
        XCTAssertEqual(results[0].matches[1].lineNumber, 4)
    }

    func testMultipleOccurrencesOnSameLineCountAsOneMatch() throws {
        let url = try createFile("test.md", content: "hello hello hello")

        let results = FileSearchService.performSearch(query: "hello", files: candidates([url]))

        // One match per line (first occurrence): multiple occurrences on a
        // single line collapse into a single match.
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matches.count, 1)
    }

    // MARK: - Diacritic insensitivity

    func testUnaccentedQueryMatchesAccentedText() throws {
        let url = try createFile("test.md", content: "memória volátil\nvolatil sem acento")

        let results = FileSearchService.performSearch(query: "volatil", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matches.count, 2)
        // The range must slice the *accented* original text correctly.
        let first = results[0].matches[0]
        XCTAssertEqual(String(first.lineContent[first.matchRange]), "volátil")
    }

    func testAccentedQueryMatchesUnaccentedText() throws {
        let url = try createFile("test.md", content: "volatil sem acento")

        let results = FileSearchService.performSearch(query: "volátil", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        let match = results[0].matches[0]
        XCTAssertEqual(String(match.lineContent[match.matchRange]), "volatil")
    }

    // MARK: - Unicode ranges

    func testMatchRangeIsValidAfterLengthChangingCaseFold() throws {
        // "İ" (U+0130) lowercases to a two-scalar sequence; the old
        // lowercased-copy offset math produced an invalid range here.
        let line = "Trip to İstanbul was great"
        let url = try createFile("test.md", content: line)

        let results = FileSearchService.performSearch(query: "was", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        let match = results[0].matches[0]
        XCTAssertEqual(String(match.lineContent[match.matchRange]), "was")
    }

    func testMatchRangeIsValidAfterEmoji() throws {
        let line = "🇧🇷🎉 party notes"
        let url = try createFile("test.md", content: line)

        let results = FileSearchService.performSearch(query: "notes", files: candidates([url]))

        XCTAssertEqual(results.count, 1)
        let match = results[0].matches[0]
        XCTAssertEqual(String(match.lineContent[match.matchRange]), "notes")
    }

    // MARK: - Service integration (async, awaits the returned task)

    func testSearchPublishesResultsAndResetsIsSearching() async throws {
        let url = try createFile("test.md", content: "Hello world")
        let folder = makeFolder(files: [url])
        let service = FileSearchService()

        let task = service.search(query: "world", folders: [folder], standaloneFiles: [])
        await task?.value

        XCTAssertEqual(service.results.count, 1)
        XCTAssertFalse(service.isSearching)
    }

    func testEmptyQueryClearsResults() async throws {
        let url = try createFile("test.md", content: "Hello world")
        let folder = makeFolder(files: [url])
        let service = FileSearchService()

        await service.search(query: "world", folders: [folder], standaloneFiles: [])?.value
        XCTAssertEqual(service.results.count, 1)

        // Empty query clears synchronously — no task to await.
        let task = service.search(query: "", folders: [folder], standaloneFiles: [])
        XCTAssertNil(task)
        XCTAssertTrue(service.results.isEmpty)
        XCTAssertFalse(service.isSearching)
    }

    func testCancelStopsSearchAndClearsResults() async throws {
        let url = try createFile("test.md", content: "Hello world")
        let folder = makeFolder(files: [url])
        let service = FileSearchService()

        await service.search(query: "world", folders: [folder], standaloneFiles: [])?.value
        XCTAssertEqual(service.results.count, 1)

        let task = service.search(query: "hello", folders: [folder], standaloneFiles: [])
        service.cancel()
        await task?.value

        // Cancelled search must not publish; cancel clears prior results.
        XCTAssertTrue(service.results.isEmpty)
        XCTAssertFalse(service.isSearching)
    }
}
