import Foundation

enum FileScanner {
    static let validExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

    /// Scan a folder for markdown files, excluding folders in the given set.
    static func scanMarkdownFiles(in folder: URL, excludedFolders: Set<String>) -> [MarkdownFileItem] {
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

            let ext = fileURL.pathExtension.lowercased()
            guard validExtensions.contains(ext) else { continue }

            let relative = fileURL.path.hasPrefix(basePath)
                ? String(fileURL.path.dropFirst(basePath.count))
                : fileURL.lastPathComponent

            let modDate = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            found.append(MarkdownFileItem(url: fileURL, relativePath: relative, modificationDate: modDate))
        }

        return found.sorted {
            $0.relativePath.localizedStandardCompare($1.relativePath) == .orderedAscending
        }
    }
}
