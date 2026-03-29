import Foundation

// MARK: - Session Store

enum SessionStore {
    private static let key = "savedSession"

    struct SessionData: Codable {
        let tabFilePaths: [String]
        let activeIndex: Int?
    }

    static func save(tabs: [TabState], activeTabID: UUID?) {
        let paths = tabs.map { $0.fileURL.path }
        let activeIndex: Int?
        if let activeID = activeTabID {
            activeIndex = tabs.firstIndex(where: { $0.id == activeID })
        } else {
            activeIndex = nil
        }
        let session = SessionData(tabFilePaths: paths, activeIndex: activeIndex)
        if let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func restore() -> (tabs: [TabState], activeIndex: Int?)? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let session = try? JSONDecoder().decode(SessionData.self, from: data) else {
            return nil
        }

        let fm = FileManager.default
        let tabs = session.tabFilePaths.compactMap { path -> TabState? in
            let url = URL(fileURLWithPath: path)
            guard fm.fileExists(atPath: path) else { return nil }
            return TabState(fileURL: url)
        }

        guard !tabs.isEmpty else { return nil }

        let activeIndex: Int?
        if let saved = session.activeIndex, saved >= 0, saved < tabs.count {
            activeIndex = saved
        } else {
            activeIndex = 0
        }

        return (tabs: tabs, activeIndex: activeIndex)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
