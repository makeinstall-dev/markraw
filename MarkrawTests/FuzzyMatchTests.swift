// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FuzzyMatchTests: XCTestCase {

    // MARK: - Basic matching

    func testExactFilenameMatch() {
        let result = fuzzyMatch(query: "README", candidate: "README.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 1000) // exact filename (without ext)
    }

    func testPrefixFilenameMatch() {
        let result = fuzzyMatch(query: "READ", candidate: "README.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 100) // prefix of filename
    }

    func testContainsInFilename() {
        let result = fuzzyMatch(query: "EADM", candidate: "README.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 50) // contained in filename
    }

    func testNoMatch() {
        let result = fuzzyMatch(query: "xyz", candidate: "README.md")
        XCTAssertFalse(result.matches)
        XCTAssertEqual(result.score, 0)
    }

    // MARK: - Case insensitivity

    func testCaseInsensitive() {
        let result = fuzzyMatch(query: "readme", candidate: "README.md")
        XCTAssertTrue(result.matches)
    }

    // MARK: - Diacritic insensitivity

    func testUnaccentedQueryMatchesAccentedFilename() {
        let result = fuzzyMatch(query: "memoria", candidate: "docs/memória.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 1000) // folds to an exact filename match
    }

    func testAccentedQueryMatchesUnaccentedFilename() {
        let result = fuzzyMatch(query: "memória", candidate: "docs/memoria.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 1000)
    }

    func testCaseInsensitiveReverse() {
        let result = fuzzyMatch(query: "README", candidate: "readme.md")
        XCTAssertTrue(result.matches)
    }

    // MARK: - Multi-token matching

    func testMultiTokenAllMatch() {
        let result = fuzzyMatch(query: "user guide", candidate: "docs/user-guide.md")
        XCTAssertTrue(result.matches)
    }

    func testMultiTokenPartialFail() {
        let result = fuzzyMatch(query: "guide xyz", candidate: "docs/user-guide.md")
        XCTAssertFalse(result.matches)
    }

    func testDirectoryNameDoesNotMatch() {
        // "docs" is only in the path, not the filename — should NOT match
        let result = fuzzyMatch(query: "docs", candidate: "docs/user-guide.md")
        XCTAssertFalse(result.matches)
    }

    func testMultiTokenScoring() {
        // "user" is prefix of filename (100), "guide" is in filename (50)
        let result = fuzzyMatch(query: "user guide", candidate: "docs/user-guide.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 100 + 50)
    }

    // MARK: - Empty query

    func testEmptyQueryMatchesEverything() {
        let result = fuzzyMatch(query: "", candidate: "anything.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 0)
    }

    func testWhitespaceOnlyQuery() {
        let result = fuzzyMatch(query: "   ", candidate: "anything.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 0)
    }

    // MARK: - Empty candidate

    func testEmptyCandidateNoMatch() {
        let result = fuzzyMatch(query: "test", candidate: "")
        XCTAssertFalse(result.matches)
    }

    func testEmptyQueryEmptyCandidate() {
        let result = fuzzyMatch(query: "", candidate: "")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 0)
    }

    // MARK: - Path-like candidates

    func testFilenameInPath() {
        let result = fuzzyMatch(query: "api", candidate: "src/services/api-client.md")
        XCTAssertTrue(result.matches)
    }

    func testPathOnlyDoesNotMatch() {
        // "src" is only in the directory path, not filename
        let result = fuzzyMatch(query: "src", candidate: "src/services/api-client.md")
        XCTAssertFalse(result.matches)
    }

    // MARK: - Scoring priority: filename >> directory >> path

    func testFilenameMatchOnly() {
        // "claude" in filename matches
        let fileMatch = fuzzyMatch(query: "claude", candidate: "docs/CLAUDE.md")
        XCTAssertTrue(fileMatch.matches)

        // "claude" only in directory path — does NOT match
        let pathMatch = fuzzyMatch(query: "claude", candidate: ".claude/worktrees/something/file.md")
        XCTAssertFalse(pathMatch.matches)
    }

    func testExactFilenameScoresHighest() {
        let exact = fuzzyMatch(query: "readme", candidate: "README.md")
        let prefix = fuzzyMatch(query: "readme", candidate: "readme-old.md")
        let contains = fuzzyMatch(query: "readme", candidate: "about-readme-file.md")
        XCTAssertGreaterThan(exact.score, prefix.score)
        XCTAssertGreaterThan(prefix.score, contains.score)
    }

    func testPrefixScoresHigherThanContains() {
        let prefix = fuzzyMatch(query: "read", candidate: "readme.md")
        let contains = fuzzyMatch(query: "eadm", candidate: "readme.md")
        XCTAssertGreaterThan(prefix.score, contains.score)
    }
}
