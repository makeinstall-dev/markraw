import Foundation

// MARK: - File Tree Node

struct FileTreeNode: Identifiable, Hashable {
    let id: String
    let name: String
    let fileURL: URL?
    let children: [FileTreeNode]?

    var isDirectory: Bool { children != nil }

    /// Total number of files in this node (recursive)
    var fileCount: Int {
        if children == nil { return 1 }
        return children?.reduce(0) { $0 + $1.fileCount } ?? 0
    }

    static func buildTree(from files: [MarkdownFileItem], parentPath: String = "") -> [FileTreeNode] {
        var rootFiles: [FileTreeNode] = []
        var dirMap: [String: [MarkdownFileItem]] = [:]

        for file in files {
            let components = file.relativePath.split(separator: "/")
            if components.count == 1 {
                rootFiles.append(FileTreeNode(
                    id: file.url.absoluteString,
                    name: file.url.lastPathComponent,
                    fileURL: file.url,
                    children: nil
                ))
            } else {
                let dir = String(components[0])
                dirMap[dir, default: []].append(MarkdownFileItem(
                    url: file.url,
                    relativePath: components.dropFirst().joined(separator: "/")
                ))
            }
        }

        var dirNodes: [FileTreeNode] = dirMap.keys.sorted().map { dirName in
            let dirPath = parentPath + "/" + dirName
            let subtree = buildTree(from: dirMap[dirName]!, parentPath: dirPath)
            return FileTreeNode(
                id: dirPath,
                name: dirName,
                fileURL: nil,
                children: subtree
            )
        }

        let sortedFiles = rootFiles.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        dirNodes.append(contentsOf: sortedFiles)
        return dirNodes
    }
}
