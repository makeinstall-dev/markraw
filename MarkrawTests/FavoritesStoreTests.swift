// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class FavoritesStoreTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "FavoritesStoreTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func makeStore() -> FavoritesStore {
        FavoritesStore(defaults: defaults)
    }

    private func seed(_ paths: [String]) {
        defaults.set(paths, forKey: "favoritePaths")
    }

    // MARK: - Toggle

    func testToggleAddsAndRemoves() {
        let store = makeStore()
        let url = URL(fileURLWithPath: "/test/file.md")

        store.toggle(url)
        XCTAssertTrue(store.isFavorite(url))

        store.toggle(url)
        XCTAssertFalse(store.isFavorite(url))
    }

    // MARK: - Duplicate handling

    func testToggleDoesNotDuplicate() {
        let store = makeStore()
        let url = URL(fileURLWithPath: "/test/file.md")

        store.toggle(url)
        store.toggle(url) // removes
        store.toggle(url) // adds back

        XCTAssertEqual(store.favorites.count, 1)
    }

    // MARK: - Multiple favorites

    func testMultipleFavorites() {
        let store = makeStore()
        let url1 = URL(fileURLWithPath: "/test/a.md")
        let url2 = URL(fileURLWithPath: "/test/b.md")
        let url3 = URL(fileURLWithPath: "/test/c.md")

        store.toggle(url1)
        store.toggle(url2)
        store.toggle(url3)

        XCTAssertEqual(store.favorites.count, 3)
        XCTAssertTrue(store.isFavorite(url1))
        XCTAssertTrue(store.isFavorite(url2))
        XCTAssertTrue(store.isFavorite(url3))
    }

    // MARK: - Remove specific favorite

    func testRemoveFavorite() {
        let store = makeStore()
        let url1 = URL(fileURLWithPath: "/test/a.md")
        let url2 = URL(fileURLWithPath: "/test/b.md")

        store.toggle(url1)
        store.toggle(url2)
        store.removeFavorite(url1)

        XCTAssertFalse(store.isFavorite(url1))
        XCTAssertTrue(store.isFavorite(url2))
        XCTAssertEqual(store.favorites.count, 1)
    }

    // MARK: - Persistence

    func testPersistsAsStringArrayAcrossInstances() {
        let store = makeStore()
        store.toggle(URL(fileURLWithPath: "/test/a.md"))
        store.toggle(URL(fileURLWithPath: "/test/b.md"))

        XCTAssertEqual(defaults.stringArray(forKey: "favoritePaths"),
                       ["/test/a.md", "/test/b.md"])

        // A second store on the same defaults sees the same favorites.
        let reloaded = makeStore()
        XCTAssertEqual(reloaded.favorites.map(\.path), ["/test/a.md", "/test/b.md"])
    }

    func testPathContainingCommaRoundTrips() {
        // Legal on macOS; the legacy comma-joined format corrupted it.
        let url = URL(fileURLWithPath: "/test/notes, drafts/a.md")
        let store = makeStore()
        store.toggle(url)

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.favorites.count, 1)
        XCTAssertTrue(reloaded.isFavorite(url))
    }

    // MARK: - Legacy migration

    func testMigratesLegacyCommaJoinedString() {
        defaults.set("/test/a.md, /test/b.md", forKey: "favoritePaths")

        let store = makeStore()
        XCTAssertEqual(store.favorites.map(\.path), ["/test/a.md", "/test/b.md"])
        // The stored value is upgraded in place to a string array.
        XCTAssertEqual(defaults.stringArray(forKey: "favoritePaths"),
                       ["/test/a.md", "/test/b.md"])
    }

    func testMigrationStandardizesPaths() {
        defaults.set("/test/sub/../a.md", forKey: "favoritePaths")

        let store = makeStore()
        XCTAssertEqual(store.favorites.map(\.path), ["/test/a.md"])
    }

    // MARK: - Normalization consistency

    func testIsFavoriteMatchesNonStandardizedURL() {
        let store = makeStore()
        store.toggle(URL(fileURLWithPath: "/test/a.md"))

        // A URL reaching the store via a different spelling of the same path
        // must still match.
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/test/sub/../a.md")))
    }

    // MARK: - Empty state

    func testEmptyFavorites() {
        let store = makeStore()
        XCTAssertTrue(store.favorites.isEmpty)
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/test/nonexistent.md")))
    }

    // MARK: - Favorites computed property returns URLs

    func testFavoritesReturnsURLs() {
        seed(["/test/a.md", "/test/b.md"])
        let store = makeStore()

        let urls = store.favorites
        XCTAssertEqual(urls.count, 2)
        XCTAssertEqual(urls[0].path, "/test/a.md")
        XCTAssertEqual(urls[1].path, "/test/b.md")
    }

    // MARK: - reparent

    func testReparentMovesDescendantsButNotSiblings() {
        seed(["/proj/docs", "/proj/docs/note.md", "/proj/docs-old/note.md"])
        let store = makeStore()

        store.reparent(under: URL(fileURLWithPath: "/proj/docs"),
                       to: URL(fileURLWithPath: "/proj/manuals"))

        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/proj/manuals")))
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/proj/manuals/note.md")))
        // Sibling whose name *contains* the old folder name must not move.
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/proj/docs-old/note.md")))
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/proj/docs")))
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/proj/docs/note.md")))
    }

    func testReparentNoOpWhenNoPathsUnderOldPrefix() {
        let store = makeStore()
        let before = store.favoritePaths
        store.reparent(under: URL(fileURLWithPath: "/proj/old"),
                       to: URL(fileURLWithPath: "/proj/new"))
        XCTAssertEqual(store.favoritePaths, before)
    }

    // MARK: - forget (delete)

    func testForgetURLDropsExactMatch() {
        seed(["/a.md", "/b.md"])
        let store = makeStore()
        store.forget(url: URL(fileURLWithPath: "/a.md"))
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/a.md")))
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/b.md")))
    }

    func testForgetURLNoOpWhenNotFavorited() {
        let store = makeStore()
        let before = store.favoritePaths
        store.forget(url: URL(fileURLWithPath: "/not-in-store.md"))
        XCTAssertEqual(store.favoritePaths, before)
    }

    func testForgetPrefixDropsFolderAndDescendantsButNotSiblings() {
        seed(["/proj/docs", "/proj/docs/note.md", "/proj/docs-old/note.md"])
        let store = makeStore()

        store.forget(prefix: URL(fileURLWithPath: "/proj/docs"))

        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/proj/docs")))
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/proj/docs/note.md")))
        // Sibling whose name *contains* the old folder name must not be touched.
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/proj/docs-old/note.md")))
    }

    func testForgetPrefixNoOpWhenNoPathsUnderPrefix() {
        let store = makeStore()
        let before = store.favoritePaths
        store.forget(prefix: URL(fileURLWithPath: "/proj/old"))
        XCTAssertEqual(store.favoritePaths, before)
    }
}
