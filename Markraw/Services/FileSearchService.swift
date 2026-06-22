// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

class FileSearchService: ObservableObject {
    @Published var results: [SearchResult] = []
    @Published var isSearching = false

    private var currentTask: Task<Void, Never>?

    /// Search for a query across all markdown files in the given folders.
    /// Cancels any previous in-flight search.
    func search(query: String, folders: [OpenFolder], standaloneFiles: [MarkdownFileItem], excludedFolders: Set<String>) {
        // Cancel previous search
        currentTask?.cancel()

        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            results = []
            isSearching = false
            return
        }

        isSearching = true

        // Gather all markdown files only
        var allFiles: [(url: URL, fileName: String, relativePath: String)] = []
        for folder in folders {
            for file in folder.files where file.isMarkdown {
                allFiles.append((url: file.url, fileName: file.url.lastPathComponent, relativePath: file.relativePath))
            }
        }
        for file in standaloneFiles where file.isMarkdown {
            allFiles.append((url: file.url, fileName: file.url.lastPathComponent, relativePath: file.relativePath))
        }

        let lowerQuery = trimmed.lowercased()

        currentTask = Task { [weak self] in
            var searchResults: [SearchResult] = []

            for file in allFiles {
                if Task.isCancelled { return }

                guard let content = try? String(contentsOf: file.url, encoding: .utf8) else { continue }

                let lines = content.components(separatedBy: .newlines)
                var matches: [SearchMatch] = []

                for (lineIndex, line) in lines.enumerated() {
                    if Task.isCancelled { return }

                    let lowerLine = line.lowercased()
                    guard let range = lowerLine.range(of: lowerQuery) else { continue }

                    // One match per line, using the first occurrence
                    let originalRange = Range(uncheckedBounds: (
                        lower: String.Index(utf16Offset: range.lowerBound.utf16Offset(in: lowerLine), in: line),
                        upper: String.Index(utf16Offset: range.upperBound.utf16Offset(in: lowerLine), in: line)
                    ))

                    matches.append(SearchMatch(
                        lineNumber: lineIndex + 1,
                        lineContent: line,
                        matchRange: originalRange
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

            if Task.isCancelled { return }

            await MainActor.run { [weak self] in
                self?.results = searchResults
                self?.isSearching = false
            }
        }
    }

    func cancel() {
        currentTask?.cancel()
        isSearching = false
    }
}
