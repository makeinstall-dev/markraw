import Foundation

// MARK: - Session Store

enum SessionStore {
    private static let key = "savedSession"

    struct SessionData: Codable {
        let folderPaths: [String]
        let tabFilePaths: [String]
        let activeIndex: Int?
    }

    static func save(folders: [OpenFolder], tabs: [TabState], activeTabID: UUID?) {
        let folderPaths = folders.map { $0.url.path }
        // Only save tabs that belong to an open folder (not standalone files)
        let folderFileURLs = Set(folders.flatMap { $0.files.map { $0.url } })
        let tabPaths = tabs.filter { folderFileURLs.contains($0.fileURL) }.map { $0.fileURL.path }

        let activeIndex: Int?
        if let activeID = activeTabID,
           let idx = tabs.firstIndex(where: { $0.id == activeID }),
           folderFileURLs.contains(tabs[idx].fileURL) {
            // Recalculate index in the filtered list
            activeIndex = tabPaths.firstIndex(of: tabs[idx].fileURL.path)
        } else {
            activeIndex = nil
        }

        let session = SessionData(folderPaths: folderPaths, tabFilePaths: tabPaths, activeIndex: activeIndex)
        if let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func restore() -> (folders: [URL], tabs: [TabState], activeIndex: Int?)? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let session = try? JSONDecoder().decode(SessionData.self, from: data) else {
            return nil
        }

        let fm = FileManager.default
        let folders = session.folderPaths.compactMap { path -> URL? in
            let url = URL(fileURLWithPath: path)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return nil }
            return url
        }

        let tabs = session.tabFilePaths.compactMap { path -> TabState? in
            guard fm.fileExists(atPath: path) else { return nil }
            return TabState(fileURL: URL(fileURLWithPath: path))
        }

        let activeIndex: Int?
        if let saved = session.activeIndex, saved >= 0, saved < tabs.count {
            activeIndex = saved
        } else {
            activeIndex = tabs.isEmpty ? nil : 0
        }

        guard !folders.isEmpty else { return nil }

        return (folders: folders, tabs: tabs, activeIndex: activeIndex)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
