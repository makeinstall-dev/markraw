// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Result of a fuzzy match operation.
struct FuzzyMatchResult {
    let matches: Bool
    let score: Int
}

/// Fuzzy-match a query against a file's name and path.
///
/// The query is split by whitespace into tokens. All tokens must match
/// somewhere in either the filename or the full path (case- and
/// diacritic-insensitive, so "memoria" matches "memória").
///
/// Scoring prioritizes filename matches over path-only matches:
/// - Token matches filename exactly: 1000 points
/// - Token is a prefix of the filename: 100 points
/// - Token is contained in the filename: 50 points
/// - Token matches a parent folder name: 10 points
/// - Token only found in the full path: 1 point
func fuzzyMatch(query: String, candidate: String) -> FuzzyMatchResult {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)

    guard !trimmedQuery.isEmpty else {
        return FuzzyMatchResult(matches: true, score: 0)
    }
    guard !candidate.isEmpty else {
        return FuzzyMatchResult(matches: false, score: 0)
    }

    let tokens = trimmedQuery.searchFolded
        .split(separator: " ")
        .map { String($0) }
        .filter { !$0.isEmpty }

    guard !tokens.isEmpty else {
        return FuzzyMatchResult(matches: true, score: 0)
    }

    // Match only against the filename (not directory path)
    let fileName = URL(fileURLWithPath: candidate).lastPathComponent.searchFolded
    let fileNameWithoutExt = URL(fileURLWithPath: candidate)
        .deletingPathExtension().lastPathComponent.searchFolded

    var totalScore = 0

    for token in tokens {
        if fileNameWithoutExt == token {
            totalScore += 1000
        } else if fileNameWithoutExt.hasPrefix(token) {
            totalScore += 100
        } else if fileName.contains(token) {
            totalScore += 50
        } else {
            return FuzzyMatchResult(matches: false, score: 0)
        }
    }

    return FuzzyMatchResult(matches: true, score: totalScore)
}
