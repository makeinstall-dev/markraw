// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// A markdown (or, when "show all files" is on, any) file discovered in a folder
/// or opened standalone.
struct MarkdownFileItem: Identifiable, Hashable {
    let id: URL
    let url: URL
    let relativePath: String
    let modificationDate: Date?
    let isMarkdown: Bool

    init(url: URL, relativePath: String, modificationDate: Date? = nil, isMarkdown: Bool = true) {
        self.id = url
        self.url = url
        self.relativePath = relativePath
        self.modificationDate = modificationDate
        self.isMarkdown = isMarkdown
    }
}

extension Array where Element == MarkdownFileItem {
    /// Apply the user's sidebar sort order. Shared by `SidebarView` and
    /// `AppState.preferredInitialFile` so the auto-opened file matches what
    /// the user sees at the top of the sidebar.
    func sorted(by order: SortOrder) -> [MarkdownFileItem] {
        switch order {
        case .nameAscending:
            return sorted { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending }
        case .nameDescending:
            return sorted { $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedDescending }
        case .dateNewest:
            return sorted { ($0.modificationDate ?? .distantPast) > ($1.modificationDate ?? .distantPast) }
        case .dateOldest:
            return sorted { ($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast) }
        }
    }
}

/// An open folder and its scanned files.
struct OpenFolder: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    var files: [MarkdownFileItem]

    static func == (lhs: OpenFolder, rhs: OpenFolder) -> Bool {
        lhs.id == rhs.id && lhs.files == rhs.files
    }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
