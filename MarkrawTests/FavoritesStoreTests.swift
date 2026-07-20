// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

final class FavoritesStoreTests: XCTestCase {

    private func makeStore() -> FavoritesStore {
        let store = FavoritesStore()
        store.setRawForTesting("")
        return store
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

        let paths = store.rawForTesting
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        XCTAssertEqual(paths.count, 1)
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

    // MARK: - Persistence format

    func testPersistenceFormat() {
        let store = makeStore()
        let url1 = URL(fileURLWithPath: "/test/a.md")
        let url2 = URL(fileURLWithPath: "/test/b.md")

        store.toggle(url1)
        store.toggle(url2)

        let raw = store.rawForTesting
        // Should be comma-separated paths
        XCTAssertTrue(raw.contains("/test/a.md"))
        XCTAssertTrue(raw.contains("/test/b.md"))
        XCTAssertTrue(raw.contains(", "))
    }

    // MARK: - Empty state

    func testEmptyFavorites() {
        let store = makeStore()
        XCTAssertTrue(store.favorites.isEmpty)
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/test/nonexistent.md")))
    }

    // MARK: - Favorites computed property returns URLs

    func testFavoritesReturnsURLs() {
        let store = makeStore()
        store.setRawForTesting("/test/a.md, /test/b.md")

        let urls = store.favorites
        XCTAssertEqual(urls.count, 2)
        XCTAssertEqual(urls[0].path, "/test/a.md")
        XCTAssertEqual(urls[1].path, "/test/b.md")
    }

    // MARK: - reparent

    func testReparentMovesDescendantsButNotSiblings() {
        let store = makeStore()
        store.setRawForTesting("/proj/docs, /proj/docs/note.md, /proj/docs-old/note.md")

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
        let before = store.rawForTesting
        store.reparent(under: URL(fileURLWithPath: "/proj/old"),
                       to: URL(fileURLWithPath: "/proj/new"))
        XCTAssertEqual(store.rawForTesting, before)
    }

    // MARK: - forget (delete)

    func testForgetURLDropsExactMatch() {
        let store = makeStore()
        store.setRawForTesting("/a.md, /b.md")
        store.forget(url: URL(fileURLWithPath: "/a.md"))
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/a.md")))
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/b.md")))
    }

    func testForgetURLNoOpWhenNotFavorited() {
        let store = makeStore()
        let before = store.rawForTesting
        store.forget(url: URL(fileURLWithPath: "/not-in-store.md"))
        XCTAssertEqual(store.rawForTesting, before)
    }

    func testForgetPrefixDropsFolderAndDescendantsButNotSiblings() {
        let store = makeStore()
        store.setRawForTesting("/proj/docs, /proj/docs/note.md, /proj/docs-old/note.md")

        store.forget(prefix: URL(fileURLWithPath: "/proj/docs"))

        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/proj/docs")))
        XCTAssertFalse(store.isFavorite(URL(fileURLWithPath: "/proj/docs/note.md")))
        // Sibling whose name *contains* the old folder name must not be touched.
        XCTAssertTrue(store.isFavorite(URL(fileURLWithPath: "/proj/docs-old/note.md")))
    }

    func testForgetPrefixNoOpWhenNoPathsUnderPrefix() {
        let store = makeStore()
        let before = store.rawForTesting
        store.forget(prefix: URL(fileURLWithPath: "/proj/old"))
        XCTAssertEqual(store.rawForTesting, before)
    }
}
