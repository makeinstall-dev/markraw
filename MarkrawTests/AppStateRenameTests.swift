// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Local FakeDialogService so the rename tests don't need to import internals
/// of AppStateDialogTests. Mirrors its prompt behavior: returns
/// `promptNameResult` from `promptForName`, records every `presentError`.
private final class RenameTestDialogService: DialogService {
    var openFilesResult: [URL] = []
    var openFoldersResult: [URL] = []
    var saveURLResult: URL?
    var pdfSaveURLResult: URL?
    var promptNameResult: String?
    private(set) var presentedErrors: [(title: String, message: String)] = []

    func chooseOpenFiles() -> [URL] { openFilesResult }
    func chooseOpenFolders() -> [URL] { openFoldersResult }
    func chooseSaveURL(title: String, suggestedName: String) -> URL? { saveURLResult }
    func choosePDFSaveURL(suggestedName: String, options: PDFExportOptions) -> (url: URL, options: PDFExportOptions)? { pdfSaveURLResult.map { ($0, options) } }
    func chooseHTMLSaveURL(suggestedName: String) -> URL? { nil }
    func promptForName(title: String, message: String, defaultName: String, confirmLabel: String) -> String? { promptNameResult }
    func confirm(title: String, message: String, confirmLabel: String, isDestructive: Bool) -> Bool { true }
    func presentError(title: String, message: String) { presentedErrors.append((title, message)) }
}

@MainActor
final class AppStateRenameTests: XCTestCase {

    // MARK: - File rename (clean tab)

    func testRenameFileMovesAndSelectsNewPath() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let dst = URL(fileURLWithPath: "/v/new.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)

        app.renameFile(at: src)

        XCTAssertFalse(fs.fileExists(src))
        XCTAssertTrue(fs.fileExists(dst))
        XCTAssertEqual(try fs.read(dst), "# Body")
        // Tab is re-pointed to the new path.
        XCTAssertEqual(app.selectedFileURL, dst)
        XCTAssertEqual(app.activeTab?.fileURL, dst)
        XCTAssertTrue(dialogs.presentedErrors.isEmpty)
    }

    func testRenameFileCancelledDoesNothing() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = nil
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)

        app.renameFile(at: src)

        XCTAssertTrue(fs.fileExists(src))
        XCTAssertEqual(try fs.read(src), "# Body")
    }

    func testRenameFileSameNameIsNoOp() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "old.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.renameFile(at: src)

        XCTAssertTrue(fs.fileExists(src))
    }

    func testRenameFileCollisionSurfacesErrorAndLeavesFileAlone() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let collision = URL(fileURLWithPath: "/v/exists.md")
        let fs = InMemoryFileSystem(files: [src: "src", collision: "dst"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "exists.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.renameFile(at: src)

        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertTrue(fs.fileExists(src))
        XCTAssertEqual(try fs.read(collision), "dst")
    }

    func testRenameFileWithSlashInNameIsRejected() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "a/b.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.renameFile(at: src)

        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertTrue(fs.fileExists(src))
    }

    // MARK: - File rename (unsaved tab)

    func testRenameFileWithUnsavedTabGatesBehindAlert() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)
        app.selectedContent = "# Edited"

        app.renameFile(at: src)

        // The rename did NOT happen yet — alert is up.
        XCTAssertTrue(app.showRenameAlert)
        XCTAssertEqual(app.pendingRenameURL, URL(fileURLWithPath: "/v/new.md"))
        XCTAssertTrue(fs.fileExists(src))
        XCTAssertFalse(fs.fileExists(URL(fileURLWithPath: "/v/new.md")))
    }

    func testCompleteRenameWithSaveSavesIntoNewPath() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let dst = URL(fileURLWithPath: "/v/new.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)
        app.selectedContent = "# Edited"

        app.renameFile(at: src)
        app.completeRenameForActiveFile(saveFirst: true)

        XCTAssertFalse(app.showRenameAlert)
        XCTAssertFalse(fs.fileExists(src))
        XCTAssertTrue(fs.fileExists(dst))
        // The save landed at the new path.
        XCTAssertEqual(try fs.read(dst), "# Edited")
        XCTAssertEqual(app.activeTab?.fileURL, dst)
    }

    func testCompleteRenameWithDiscardDropsEdits() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let dst = URL(fileURLWithPath: "/v/new.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)
        app.selectedContent = "# Edited"

        app.renameFile(at: src)
        app.completeRenameForActiveFile(saveFirst: false)

        XCTAssertFalse(app.showRenameAlert)
        XCTAssertFalse(fs.fileExists(src))
        XCTAssertTrue(fs.fileExists(dst))
        // Edits were discarded — disk content survives at the new path.
        XCTAssertEqual(try fs.read(dst), "# Body")
    }

    func testCancelPendingRenameClearsState() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)
        app.selectedContent = "# Edited"

        app.renameFile(at: src)
        app.cancelPendingRename()

        XCTAssertFalse(app.showRenameAlert)
        XCTAssertNil(app.pendingRenameURL)
        XCTAssertTrue(fs.fileExists(src))
    }

    // MARK: - Standalone file rename

    func testRenameStandaloneFileUpdatesStandaloneEntry() throws {
        let src = URL(fileURLWithPath: "/v/old.md")
        let fs = InMemoryFileSystem(files: [src: "# Body"])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new.md"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)

        app.renameFile(at: src)

        // The standalone entry was rewritten in place (not removed-and-readded).
        let urls = app.standaloneFiles.map { $0.url }
        XCTAssertEqual(urls, [URL(fileURLWithPath: "/v/new.md")])
    }

    // MARK: - Folder rename

    func testRenameFolderMovesAndRescans() {
        let folder = URL(fileURLWithPath: "/v/old")
        let newFolder = URL(fileURLWithPath: "/v/new")
        // Pre-seed only the old folder; the new name must not exist.
        let fs = InMemoryFileSystem(directories: [folder])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        let items = [MarkdownFileItem(url: folder.appendingPathComponent("a.md"),
                                      relativePath: "a.md")]
        _ = app.workspace.addFolder(folder)
        app.workspace.openFolders[0].files = items

        app.renameFolder(at: folder)

        XCTAssertFalse(fs.fileExists(folder))
        XCTAssertTrue(fs.fileExists(newFolder))
        XCTAssertTrue(dialogs.presentedErrors.isEmpty)
    }

    func testRenameFolderRepointsOpenTabsInsideIt() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let fileInside = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [fileInside: "# Note"],
            directories: [folder]
        )
        let dialogs = RenameTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        // Open the nested file directly so it's tracked as a standalone.
        app.openFile(fileInside)
        // Reset prompt to "manuals" for the folder rename.
        dialogs.promptNameResult = "manuals"

        app.renameFolder(at: folder)

        let expectedNewFile = URL(fileURLWithPath: "/v/manuals/note.md")
        XCTAssertEqual(app.activeTab?.fileURL, expectedNewFile)
        XCTAssertTrue(fs.fileExists(expectedNewFile))
    }

    func testRenameFolderRepointsFavoritesUnderIt() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let fileInside = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [fileInside: "# Note"],
            directories: [folder]
        )
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "manuals"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.favorites.toggle(fileInside)
        app.favorites.toggle(folder)
        XCTAssertTrue(app.favorites.isFavorite(fileInside))
        XCTAssertTrue(app.favorites.isFavorite(folder))

        app.renameFolder(at: folder)

        let expectedNewFile = URL(fileURLWithPath: "/v/manuals/note.md")
        let expectedNewFolder = URL(fileURLWithPath: "/v/manuals")
        XCTAssertTrue(app.favorites.isFavorite(expectedNewFile))
        XCTAssertTrue(app.favorites.isFavorite(expectedNewFolder))
        // Old paths are gone.
        XCTAssertFalse(app.favorites.isFavorite(fileInside))
        XCTAssertFalse(app.favorites.isFavorite(folder))
    }

    func testRenameFolderRepointsStandaloneFilesInsideIt() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let fileInside = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [fileInside: "# Note"],
            directories: [folder]
        )
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "manuals"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        // Open the nested file as standalone so it ends up in standaloneFiles.
        app.openFile(fileInside)
        let oldStandaloneURL = app.standaloneFiles.first?.url
        XCTAssertEqual(oldStandaloneURL, fileInside)

        app.renameFolder(at: folder)

        let urls = app.standaloneFiles.map { $0.url }
        XCTAssertEqual(urls, [URL(fileURLWithPath: "/v/manuals/note.md")])
    }

    func testRenameFolderCollisionSurfacesError() {
        let folder = URL(fileURLWithPath: "/v/old")
        let collision = URL(fileURLWithPath: "/v/new")
        let fs = InMemoryFileSystem(directories: [folder, collision])
        let dialogs = RenameTestDialogService()
        dialogs.promptNameResult = "new"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.renameFolder(at: folder)

        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertTrue(fs.fileExists(folder))
    }
}
