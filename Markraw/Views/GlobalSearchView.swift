// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import Combine

struct GlobalSearchView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var searchService = FileSearchService()
    @State private var query = ""
    @State private var debounceTask: Task<Void, Never>?
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                TextField("Search in all files (⌘ ⇧ F)", text: $query)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .focused($isFocused)
                    // Switching to the Search panel mounts this view fresh with
                    // focusGlobalSearch already true, so .onChange never fires —
                    // handle that case in .onAppear. Both defer the focus so the
                    // newly-appeared field is ready to accept it.
                    .onAppear {
                        if appState.focusGlobalSearch { requestFocus() }
                    }
                    .onChange(of: appState.focusGlobalSearch) { focused in
                        if focused { requestFocus() }
                    }
                if searchService.isSearching {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.7)
                }
                if !query.isEmpty {
                    Button {
                        query = ""
                        searchService.results = []
                        searchService.cancel()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                }
            }
            .padding(8)

            Divider()

            // Results
            if query.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("Search across all open files")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if searchService.isSearching && searchService.results.isEmpty {
                VStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Searching...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if searchService.results.isEmpty && !searchService.isSearching {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("No results found")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                resultCountBar
                resultsList
            }
        }
        .onChange(of: query) { newQuery in
            debounceTask?.cancel()
            debounceTask = Task {
                try? await Task.sleep(nanoseconds: 300_000_000) // 300ms
                guard !Task.isCancelled else { return }
                searchService.search(
                    query: newQuery,
                    folders: appState.openFolders,
                    standaloneFiles: appState.standaloneFiles,
                    excludedFolders: appState.excludedFolders
                )
            }
        }
    }

    /// Focus the search field on the next runloop tick and clear the request
    /// flag. Deferring lets a just-mounted field become focusable first.
    private func requestFocus() {
        DispatchQueue.main.async {
            isFocused = true
            appState.focusGlobalSearch = false
        }
    }

    private var resultCountBar: some View {
        HStack {
            let totalMatches = searchService.results.reduce(0) { $0 + $1.matches.count }
            let fileCount = searchService.results.count
            // Plural-varied in the String Catalog on BOTH counts (match count
            // and file count) so every language inflects correctly.
            Text(String(localized: "\(totalMatches) matches in \(fileCount) files",
                        comment: "Search results summary bar. Vary by plural on both the match count and the file count."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(.controlBackgroundColor))
    }

    private var resultsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(searchService.results) { result in
                    SearchResultFileSection(result: result) { url, lineContent in
                        appState.selectFile(url)
                        // Scroll to the matching line after a brief delay (file needs to load)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            let escaped = lineContent
                                .replacingOccurrences(of: "\\", with: "\\\\")
                                .replacingOccurrences(of: "'", with: "\\'")
                                .replacingOccurrences(of: "\n", with: "")
                                .trimmingCharacters(in: .whitespaces)
                            let js = """
                            (function() {
                                var walker = document.createTreeWalker(document.getElementById('content'), NodeFilter.SHOW_TEXT);
                                while (walker.nextNode()) {
                                    if (walker.currentNode.textContent.includes('\(escaped.prefix(60))')) {
                                        walker.currentNode.parentElement.scrollIntoView({ behavior: 'smooth', block: 'center' });
                                        break;
                                    }
                                }
                            })();
                            """
                            appState.webView?.evaluateJavaScript(js) { _, _ in }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Search Result File Section

struct SearchResultFileSection: View {
    let result: SearchResult
    let onSelect: (URL, String) -> Void
    @State private var isExpanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // File header
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 12)
                    Image(systemName: "doc.text")
                        .font(.system(size: 12))
                        .foregroundStyle(.blue)
                    Text(result.fileName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Text(result.relativePath)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    Spacer()
                    Text("\(result.matches.count)")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.secondary.opacity(0.15))
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(result.fileName)

            // Match lines
            if isExpanded {
                ForEach(result.matches) { match in
                    SearchMatchRow(match: match) {
                        onSelect(result.fileURL, match.lineContent)
                    }
                }
            }
        }
    }
}

// MARK: - Search Match Row

struct SearchMatchRow: View {
    let match: SearchMatch
    let onTap: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 6) {
                Text("\(match.lineNumber)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .frame(width: 32, alignment: .trailing)

                highlightedLine
                    .font(.system(size: 12, design: .monospaced))
                    .lineLimit(2)

                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(isHovered ? Color.primary.opacity(0.06) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }

    private var highlightedLine: Text {
        let line = match.lineContent
        let range = match.matchRange

        // Safety: make sure the range is valid for the line
        guard range.lowerBound >= line.startIndex,
              range.upperBound <= line.endIndex else {
            return Text(line)
        }

        let before = String(line[line.startIndex..<range.lowerBound])
        let matched = String(line[range])
        let after = String(line[range.upperBound..<line.endIndex])

        return Text(before)
            + Text(matched)
                .foregroundColor(.primary)
                .bold()
                .underline()
            + Text(after)
                .foregroundColor(.secondary)
    }
}
