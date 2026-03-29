import Foundation

/// Result of a fuzzy match operation.
struct FuzzyMatchResult {
    let matches: Bool
    let score: Int
}

/// Fuzzy-match a query against a candidate string.
///
/// The query is split by whitespace into tokens. All tokens must match
/// somewhere in the candidate (case-insensitive) for the result to be
/// considered a match.
///
/// Scoring:
/// - Exact match of candidate: 100 points
/// - Each token that is a prefix of the candidate: 10 points
/// - Each token that is contained in the candidate: 1 point
func fuzzyMatch(query: String, candidate: String) -> FuzzyMatchResult {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)

    // Empty query matches everything with score 0
    guard !trimmedQuery.isEmpty else {
        return FuzzyMatchResult(matches: true, score: 0)
    }

    // Empty candidate cannot match a non-empty query
    guard !candidate.isEmpty else {
        return FuzzyMatchResult(matches: false, score: 0)
    }

    let lowerCandidate = candidate.lowercased()
    let tokens = trimmedQuery.lowercased()
        .split(separator: " ")
        .map { String($0) }
        .filter { !$0.isEmpty }

    guard !tokens.isEmpty else {
        return FuzzyMatchResult(matches: true, score: 0)
    }

    var totalScore = 0

    for token in tokens {
        guard lowerCandidate.contains(token) else {
            return FuzzyMatchResult(matches: false, score: 0)
        }

        // Score: exact > prefix > contains
        if lowerCandidate == token {
            totalScore += 100
        } else if lowerCandidate.hasPrefix(token) {
            totalScore += 10
        } else {
            totalScore += 1
        }
    }

    return FuzzyMatchResult(matches: true, score: totalScore)
}
