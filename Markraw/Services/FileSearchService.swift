// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

@MainActor
class FileSearchService: ObservableObject {
    @Published private(set) var results: [SearchResult] = []
    @Published private(set) var isSearching = false

    private var currentTask: Task<Void, Never>?

    /// A file candidate for searching — a value type so the search engine can
    /// run detached from the store that produced it.
    struct Candidate {
        let url: URL
        let fileName: String
        let relativePath: String
    }

    /// Search for a query across all markdown files in the given folders.
    /// Cancels any previous in-flight search. Returns the search task so
    /// callers (tests) can await completion deterministically.
    @discardableResult
    func search(query: String, folders: [OpenFolder], standaloneFiles: [MarkdownFileItem]) -> Task<Void, Never>? {
        // Cancel previous search
        currentTask?.cancel()

        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            results = []
            isSearching = false
            return nil
        }

        isSearching = true

        // Gather all markdown files only (exclusions were already applied by
        // FileScanner when these lists were produced).
        var allFiles: [Candidate] = []
        for folder in folders {
            for file in folder.files where file.isMarkdown {
                allFiles.append(Candidate(url: file.url, fileName: file.url.lastPathComponent, relativePath: file.relativePath))
            }
        }
        for file in standaloneFiles where file.isMarkdown {
            allFiles.append(Candidate(url: file.url, fileName: file.url.lastPathComponent, relativePath: file.relativePath))
        }

        let task = Task { [weak self] in
            let searchResults = await Task.detached(priority: .userInitiated) {
                Self.performSearch(query: trimmed, files: allFiles)
            }.value

            guard !Task.isCancelled else { return }

            await MainActor.run { [weak self] in
                self?.results = searchResults
                self?.isSearching = false
            }
        }
        currentTask = task
        return task
    }

    /// The pure search engine: reads each candidate file and collects the
    /// first case-insensitive match per line. Synchronous and stateless so
    /// tests can call it directly; checks `Task.isCancelled` between files so
    /// a superseded search stops reading promptly.
    nonisolated static func performSearch(query: String, files: [Candidate]) -> [SearchResult] {
        var searchResults: [SearchResult] = []

        for file in files {
            if Task.isCancelled { return searchResults }

            guard let content = try? String(contentsOf: file.url, encoding: .utf8) else { continue }

            let lines = content.components(separatedBy: .newlines)
            var matches: [SearchMatch] = []

            for (lineIndex, line) in lines.enumerated() {
                // Match on the original line so the range is valid by
                // construction — comparing against line.lowercased() breaks
                // for length-changing case folds (e.g. İ → i̇).
                guard let range = line.range(of: query, options: String.searchFoldingOptions) else { continue }

                matches.append(SearchMatch(
                    lineNumber: lineIndex + 1,
                    lineContent: line,
                    matchRange: range
                ))
            }

            if !matches.isEmpty {
                searchResults.append(SearchResult(
                    id: file.url,
                    fileURL: file.url,
                    fileName: file.fileName,
                    relativePath: file.relativePath,
                    matches: matches
                ))
            }
        }

        return searchResults
    }

    /// Cancel any in-flight search and clear the results list.
    func cancel() {
        currentTask?.cancel()
        results = []
        isSearching = false
    }
}
