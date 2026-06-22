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

    // MARK: - Private

    private func addFavorite(_ url: URL) {
        guard !isFavorite(url) else { return }
        var paths = favoritePaths
        paths.append(url.path)
        favoritePathsRaw = paths.joined(separator: ", ")
        changeToken += 1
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
