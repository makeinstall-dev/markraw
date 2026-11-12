// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

/// Persists favorite file paths as a native string array in UserDefaults.
/// Paths are stored standardized (`standardizedFileURL.path`) so lookups,
/// deletes, and folder renames all agree on what a path looks like — and the
/// array format survives paths containing commas, which the legacy
/// comma-joined string could not.
@MainActor
final class FavoritesStore: ObservableObject {
    private static let key = "favoritePaths"
    private let defaults: UserDefaults

    @Published private(set) var favoritePaths: [String] {
        didSet { defaults.set(favoritePaths, forKey: Self.key) }
    }

    init(defaults: UserDefaults = LaunchMode.defaults) {
        self.defaults = defaults
        if let array = defaults.stringArray(forKey: Self.key) {
            favoritePaths = array
        } else if let legacy = defaults.string(forKey: Self.key) {
            // One-time migration from the legacy comma-joined string, using
            // the old parser so existing values round-trip. Overwrites the
            // value in place (didSet doesn't fire during init).
            let migrated = legacy
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .map { URL(fileURLWithPath: $0).standardizedFileURL.path }
            favoritePaths = migrated
            defaults.set(migrated, forKey: Self.key)
        } else {
            favoritePaths = []
        }
    }

    // MARK: - Computed

    var favorites: [URL] {
        favoritePaths.map { URL(fileURLWithPath: $0) }
    }

    // MARK: - Methods

    func isFavorite(_ url: URL) -> Bool {
        favoritePaths.contains(normalize(url))
    }

    func toggle(_ url: URL) {
        if isFavorite(url) {
            removeFavorite(url)
        } else {
            addFavorite(url)
        }
    }

    func removeFavorite(_ url: URL) {
        let path = normalize(url)
        favoritePaths.removeAll { $0 == path }
    }

    /// Drop a single favorite by exact path match. No-op if the path isn't
    /// favorited. Used by the file-delete flow.
    func forget(url: URL) {
        forget(prefix: url)
    }

    /// Drop every favorite at `prefix` or under `prefix/...`. The path
    /// matching mirrors `reparent(under:to:)` so a folder named `docs` never
    /// touches a sibling named `docs-old`. Used by the folder-delete flow.
    func forget(prefix: URL) {
        let root = normalize(prefix)
        let rootWithSep = root.hasSuffix("/") ? root : root + "/"

        let updated = favoritePaths.filter { path in
            path != root && !path.hasPrefix(rootWithSep)
        }

        guard updated.count != favoritePaths.count else { return }
        favoritePaths = updated
    }

    /// Re-point every favorite whose path lives under `oldPrefix` to the same
    /// suffix under `newPrefix`. Used after renaming a folder so that favorites
    /// pointing at files inside the folder follow along. Paths are matched by
    /// `path == oldPrefix` (the folder itself) or `path.hasPrefix(oldPrefix + "/")`
    /// (descendants), so a folder named `docs` never matches a sibling named
    /// `docs-old`.
    func reparent(under oldPrefix: URL, to newPrefix: URL) {
        let oldRoot = normalize(oldPrefix)
        let newRoot = normalize(newPrefix)
        let oldRootWithSep = oldRoot.hasSuffix("/") ? oldRoot : oldRoot + "/"
        let newRootWithSep = newRoot.hasSuffix("/") ? newRoot : newRoot + "/"

        let updated = favoritePaths.map { path -> String in
            if path == oldRoot { return newRoot }
            if path.hasPrefix(oldRootWithSep) {
                return newRootWithSep + path.dropFirst(oldRootWithSep.count)
            }
            return path
        }

        guard updated != favoritePaths else { return }
        favoritePaths = updated
    }

    // MARK: - Private

    private func addFavorite(_ url: URL) {
        guard !isFavorite(url) else { return }
        favoritePaths.append(normalize(url))
    }

    /// Normalize a URL's path so every API (add/remove/lookup/forget/reparent)
    /// matches the same representation, regardless of trailing slashes or
    /// `..`/`.` components in the incoming URL.
    private func normalize(_ url: URL) -> String {
        url.standardizedFileURL.path
    }
}
