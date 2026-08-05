// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

enum FileScanner {
    static let validExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

    /// Scan a folder for files, excluding folders in the given set.
    /// When `includeAllFiles` is true, returns all files (with `isMarkdown` flag).
    /// When false, only returns markdown files.
    static func scanFiles(in folder: URL, excludedFolders: Set<String>, includeAllFiles: Bool = false) -> [MarkdownFileItem] {
        var found: [MarkdownFileItem] = []
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey, .contentModificationDateKey],
            options: []
        ) else { return [] }

        let basePath = folder.path + "/"

        for case let fileURL as URL in enumerator {
            let resourceValues = try? fileURL.resourceValues(
                forKeys: [.isRegularFileKey, .isDirectoryKey, .contentModificationDateKey]
            )

            if excludedFolders.contains(fileURL.lastPathComponent) {
                // Only skip recursion for matched *directories*. Calling
                // skipDescendants() for a matched file (e.g. ".DS_Store", which
                // is in the excluded set) corrupts the enumerator's traversal
                // and silently drops a sibling directory's contents.
                if resourceValues?.isDirectory ?? false {
                    enumerator.skipDescendants()
                }
                continue
            }

            // Skip directories themselves (we only want files)
            guard resourceValues?.isRegularFile ?? false else { continue }

            // The app's own transient files (preview/PDF-export temp pages)
            // must never surface in the sidebar, even with Show All Files on.
            // Deliberately narrow — other hidden files stay listable.
            guard !fileURL.lastPathComponent.hasPrefix(".markraw-") else { continue }

            let ext = fileURL.pathExtension.lowercased()
            let isMarkdown = validExtensions.contains(ext)

            guard isMarkdown || includeAllFiles else { continue }

            let relative = fileURL.path.hasPrefix(basePath)
                ? String(fileURL.path.dropFirst(basePath.count))
                : fileURL.lastPathComponent

            let modDate = resourceValues?.contentModificationDate
            found.append(MarkdownFileItem(url: fileURL, relativePath: relative, modificationDate: modDate, isMarkdown: isMarkdown))
        }

        return found.sorted {
            $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending
        }
    }
}
