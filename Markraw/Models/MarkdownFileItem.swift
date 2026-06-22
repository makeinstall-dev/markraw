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
