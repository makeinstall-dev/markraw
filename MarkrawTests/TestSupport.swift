// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

extension XCTestCase {
    /// A `FavoritesStore` backed by a throwaway UserDefaults suite that is
    /// removed when the current test finishes. Every test-constructed
    /// `AppState` must use this — the initializer's default store writes to
    /// the real `favoritePaths` key in `UserDefaults.standard`, which would
    /// corrupt the developer's actual favorites on every test run.
    @MainActor
    func isolatedFavorites() -> FavoritesStore {
        let name = "IsolatedFavorites-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: name) else {
            fatalError("could not create UserDefaults suite \(name)")
        }
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return FavoritesStore(defaults: defaults)
    }
}
