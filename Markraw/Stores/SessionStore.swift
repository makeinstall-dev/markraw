// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - Snapshot

/// What one window restores at launch: its workspace and tabs. Paths are
/// standardized absolute paths (`standardizedFileURL.path`), as in
/// `FavoritesStore`. Scroll positions, search state, navigation history and
/// unsaved edits are deliberately not part of it.
struct WindowSnapshot: Codable, Equatable {
    var folders: [String] = []
    var standaloneFiles: [String] = []
    var tabs: [String] = []
    var activeTab: String?
    var viewMode: String = ViewMode.preview.rawValue
    var sidebarPanel: String = SidebarPanel.explorer.rawValue
    var sidebarVisible: Bool = true
}

/// Every window open at quit, in restore order: the front window last, so
/// it's opened last and ends up in front again.
struct SessionSnapshot: Codable, Equatable {
    var windows: [WindowSnapshot]
}

extension URL {
    /// The path form stored in a snapshot.
    var sessionPath: String { standardizedFileURL.path }
}

// MARK: - Store

/// Persists the last session as JSON in UserDefaults (injectable, like
/// `FavoritesStore`, so tests use an isolated suite).
@MainActor
final class SessionStore {
    nonisolated static let key = "sessionSnapshot"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = LaunchMode.defaults) {
        self.defaults = defaults
    }

    /// The saved session, or nil if there is none (or it can't be decoded —
    /// a corrupt or future-format snapshot just means starting fresh).
    func load() -> SessionSnapshot? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(SessionSnapshot.self, from: data)
    }

    func save(_ snapshot: SessionSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        if defaults.data(forKey: Self.key) != data {
            defaults.set(data, forKey: Self.key)
        }
    }

    func clear() {
        defaults.removeObject(forKey: Self.key)
    }
}
