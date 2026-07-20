// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

class FavoritesStore: ObservableObject {
    @AppStorage("favoritePaths") private var favoritePathsRaw: String = ""

    /// Published trigger so SwiftUI views update when favorites change.
    /// We bump this manually after mutating `favoritePathsRaw`.
    @Published private var changeToken = 0

    // MARK: - Computed

    var favorites: [URL] {
        _ = changeToken // read to subscribe SwiftUI
        return favoritePathsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { URL(fileURLWithPath: $0) }
    }

    // MARK: - Methods

    func isFavorite(_ url: URL) -> Bool {
        favoritePaths.contains(url.path)
    }

    func toggle(_ url: URL) {
        if isFavorite(url) {
            removeFavorite(url)
        } else {
            addFavorite(url)
        }
    }

    func removeFavorite(_ url: URL) {
        var paths = favoritePaths
        paths.removeAll { $0 == url.path }
        favoritePathsRaw = paths.joined(separator: ", ")
        changeToken += 1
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
        let root = standardize(prefix)
        let rootWithSep = root.hasSuffix("/") ? root : root + "/"

        let updated = favoritePaths.filter { path in
            path != root && !path.hasPrefix(rootWithSep)
        }

        guard updated.count != favoritePaths.count else { return }
        favoritePathsRaw = updated.joined(separator: ", ")
        changeToken += 1
    }

    /// Re-point every favorite whose path lives under `oldPrefix` to the same
    /// suffix under `newPrefix`. Used after renaming a folder so that favorites
    /// pointing at files inside the folder follow along. Paths are matched by
    /// `path == oldPrefix` (the folder itself) or `path.hasPrefix(oldPrefix + "/")`
    /// (descendants), so a folder named `docs` never matches a sibling named
    /// `docs-old`.
    func reparent(under oldPrefix: URL, to newPrefix: URL) {
        let oldRoot = standardize(oldPrefix)
        let newRoot = standardize(newPrefix)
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
        favoritePathsRaw = updated.joined(separator: ", ")
        changeToken += 1
    }

    // MARK: - Private

    private func addFavorite(_ url: URL) {
        guard !isFavorite(url) else { return }
        var paths = favoritePaths
        paths.append(url.path)
        favoritePathsRaw = paths.joined(separator: ", ")
        changeToken += 1
    }

    /// Normalize a URL's path so prefix matching is consistent regardless of
    /// trailing slashes or symlink resolution differences.
    private func standardize(_ url: URL) -> String {
        url.standardizedFileURL.path
    }

    private var favoritePaths: [String] {
        favoritePathsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    // MARK: - Testing support

    /// For unit tests: directly set the raw string (avoids UserDefaults dependency)
    func setRawForTesting(_ raw: String) {
        favoritePathsRaw = raw
        changeToken += 1
    }

    /// For unit tests: read the raw string
    var rawForTesting: String {
        favoritePathsRaw
    }
}
