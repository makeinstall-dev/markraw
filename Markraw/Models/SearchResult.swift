// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

struct SearchMatch: Identifiable {
    let id = UUID()
    let lineNumber: Int
    let lineContent: String
    let matchRange: Range<String.Index>
}

struct SearchResult: Identifiable {
    let id: URL
    let fileURL: URL
    let fileName: String
    let relativePath: String
    let matches: [SearchMatch]
}
