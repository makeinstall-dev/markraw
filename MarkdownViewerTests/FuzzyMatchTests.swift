import XCTest
@testable import MarkdownViewer

final class FuzzyMatchTests: XCTestCase {

    // MARK: - Basic matching

    func testExactMatch() {
        let result = fuzzyMatch(query: "README.md", candidate: "README.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 100) // exact match
    }

    func testPrefixMatch() {
        let result = fuzzyMatch(query: "READ", candidate: "README.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 10) // prefix match
    }

    func testContainsMatch() {
        let result = fuzzyMatch(query: "EADM", candidate: "README.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 1) // contains match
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

    func testCaseInsensitiveReverse() {
        let result = fuzzyMatch(query: "README", candidate: "readme.md")
        XCTAssertTrue(result.matches)
    }

    // MARK: - Multi-token matching

    func testMultiTokenAllMatch() {
        let result = fuzzyMatch(query: "docs guide", candidate: "docs/user-guide.md")
        XCTAssertTrue(result.matches)
    }

    func testMultiTokenPartialFail() {
        let result = fuzzyMatch(query: "docs xyz", candidate: "docs/user-guide.md")
        XCTAssertFalse(result.matches)
    }

    func testMultiTokenScoring() {
        // "docs" is prefix, "guide" is contains
        let result = fuzzyMatch(query: "docs guide", candidate: "docs/user-guide.md")
        XCTAssertTrue(result.matches)
        XCTAssertEqual(result.score, 10 + 1) // prefix + contains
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

    func testPathMatching() {
        let result = fuzzyMatch(query: "api", candidate: "src/services/api-client.md")
        XCTAssertTrue(result.matches)
    }

    func testDeepPathMultiToken() {
        let result = fuzzyMatch(query: "src api", candidate: "src/services/api-client.md")
        XCTAssertTrue(result.matches)
    }

    // MARK: - Scoring comparison

    func testExactScoresHigherThanPrefix() {
        let exact = fuzzyMatch(query: "readme.md", candidate: "readme.md")
        let prefix = fuzzyMatch(query: "readme.md", candidate: "readme.md.bak")
        XCTAssertGreaterThan(exact.score, prefix.score)
    }

    func testPrefixScoresHigherThanContains() {
        let prefix = fuzzyMatch(query: "read", candidate: "readme.md")
        let contains = fuzzyMatch(query: "eadm", candidate: "readme.md")
        XCTAssertGreaterThan(prefix.score, contains.score)
    }
}
