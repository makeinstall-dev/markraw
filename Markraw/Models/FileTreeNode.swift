// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - File Tree Node

struct FileTreeNode: Identifiable, Hashable {
    let id: String
    let name: String
    let fileURL: URL?
    let children: [FileTreeNode]?
    let modificationDate: Date?
    let isMarkdown: Bool

    var isDirectory: Bool { children != nil }

    /// Count of markdown files only (used for badges)
    var fileCount: Int {
        if children == nil { return isMarkdown ? 1 : 0 }
        return children?.reduce(0) { $0 + $1.fileCount } ?? 0
    }

    static func buildTree(from files: [MarkdownFileItem], parentPath: String = "", sortOrder: SortOrder = .nameAscending) -> [FileTreeNode] {
        var rootFiles: [FileTreeNode] = []
        var dirMap: [String: [MarkdownFileItem]] = [:]

        for file in files {
            let components = file.relativePath.split(separator: "/")
            if components.count == 1 {
                rootFiles.append(FileTreeNode(
                    id: file.url.absoluteString,
                    name: file.url.lastPathComponent,
                    fileURL: file.url,
                    children: nil,
                    modificationDate: file.modificationDate,
                    isMarkdown: file.isMarkdown
                ))
            } else {
                let dir = String(components[0])
                dirMap[dir, default: []].append(MarkdownFileItem(
                    url: file.url,
                    relativePath: components.dropFirst().joined(separator: "/"),
                    modificationDate: file.modificationDate,
                    isMarkdown: file.isMarkdown
                ))
            }
        }

        var dirNodes: [FileTreeNode] = dirMap.keys.sorted().map { dirName in
            let dirPath = parentPath + "/" + dirName
            let subtree = buildTree(from: dirMap[dirName]!, parentPath: dirPath, sortOrder: sortOrder)
            return FileTreeNode(
                id: dirPath,
                name: dirName,
                fileURL: nil,
                children: subtree,
                modificationDate: nil,
                isMarkdown: true
            )
        }

        let sorted: [FileTreeNode]
        switch sortOrder {
        case .nameAscending:
            sorted = rootFiles.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .nameDescending:
            sorted = rootFiles.sorted { $0.name.localizedStandardCompare($1.name) == .orderedDescending }
        case .dateNewest:
            sorted = rootFiles.sorted { ($0.modificationDate ?? .distantPast) > ($1.modificationDate ?? .distantPast) }
        case .dateOldest:
            sorted = rootFiles.sorted { ($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast) }
        }

        dirNodes.append(contentsOf: sorted)
        return dirNodes
    }
}
