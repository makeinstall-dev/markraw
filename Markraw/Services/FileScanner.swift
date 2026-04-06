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
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: []
        ) else { return [] }

        let basePath = folder.path + "/"

        for case let fileURL as URL in enumerator {
            if excludedFolders.contains(fileURL.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }

            // Skip directories themselves (we only want files)
            let isFile = (try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
            guard isFile else { continue }

            let ext = fileURL.pathExtension.lowercased()
            let isMarkdown = validExtensions.contains(ext)

            guard isMarkdown || includeAllFiles else { continue }

            let relative = fileURL.path.hasPrefix(basePath)
                ? String(fileURL.path.dropFirst(basePath.count))
                : fileURL.lastPathComponent

            let modDate = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            found.append(MarkdownFileItem(url: fileURL, relativePath: relative, modificationDate: modDate, isMarkdown: isMarkdown))
        }

        return found.sorted {
            $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending
        }
    }
}
