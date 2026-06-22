// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

/// Typed, centralized access to the user settings that `AppState` depends on.
/// Backed by `UserDefaults` (injectable so tests can use an isolated suite).
/// Views that bind these keys with `@AppStorage` stay in sync because the
/// production store reads/writes the same keys in `.standard`.
final class SettingsStore: ObservableObject {

    static let defaultExcludedFolders = ".git, .svn, .hg, .DS_Store, .Spotlight-V100, .Trashes, node_modules, .next, bower_components, build, dist, .build, DerivedData, Pods, Carthage, __pycache__, .venv, venv, .tox, target, .gradle"

    private enum Key {
        static let excludedFolders = "excludedFolders"
        static let sortOrder = "sortOrder"
        static let showAllFiles = "showAllFiles"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Excluded folders

    var excludedFoldersRaw: String {
        get { defaults.string(forKey: Key.excludedFolders) ?? Self.defaultExcludedFolders }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.excludedFolders) }
    }

    /// Parsed set of folder names to skip during scanning.
    var excludedFolders: Set<String> {
        Set(excludedFoldersRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty })
    }

    // MARK: - Sort order

    var sortOrder: SortOrder {
        get { SortOrder(rawValue: defaults.string(forKey: Key.sortOrder) ?? SortOrder.nameAscending.rawValue) ?? .nameAscending }
        set { objectWillChange.send(); defaults.set(newValue.rawValue, forKey: Key.sortOrder) }
    }

    // MARK: - Show all files

    var showAllFiles: Bool {
        get { defaults.bool(forKey: Key.showAllFiles) } // absent → false, matching @AppStorage default
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.showAllFiles) }
    }
}
