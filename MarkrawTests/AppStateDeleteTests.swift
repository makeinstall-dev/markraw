// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Local FakeDialogService for the delete tests — mirrors the
/// `RenameTestDialogService` shape. We don't need any pre-scripted results
/// for delete flows (the confirm path is driven directly via
/// `confirmDeleteFile` / `confirmDeleteFolder`, not through the prompt), so
/// `promptNameResult` stays nil and `presentError` is just recorded.
private final class DeleteTestDialogService: DialogService {
    var openFilesResult: [URL] = []
    var openFoldersResult: [URL] = []
    var saveURLResult: URL?
    var pdfSaveURLResult: URL?
    var promptNameResult: String?
    private(set) var presentedErrors: [(title: String, message: String)] = []

    func chooseOpenFiles() -> [URL] { openFilesResult }
    func chooseOpenFolders() -> [URL] { openFoldersResult }
    func chooseSaveURL(title: String, suggestedName: String) -> URL? { saveURLResult }
    func choosePDFSaveURL(suggestedName: String) -> URL? { pdfSaveURLResult }
    func chooseHTMLSaveURL(suggestedName: String) -> URL? { nil }
    func promptForName(title: String, message: String, defaultName: String) -> String? { promptNameResult }
    func presentError(title: String, message: String) { presentedErrors.append((title, message)) }
}

@MainActor
final class AppStateDeleteTests: XCTestCase {

    // MARK: - File delete (clean tab)

    func testDeleteFileOpensConfirmAndRemovesFromDisk() throws {
        let url = URL(fileURLWithPath: "/v/a.md")
        let fs = InMemoryFileSystem(files: [url: "# Body"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(url)

        app.deleteFile(at: url)

        // The delete did not happen yet — confirm is up.
        XCTAssertTrue(app.showDeleteFileAlert)
        XCTAssertEqual(app.pendingDeleteFileURL, url)
        XCTAssertTrue(fs.fileExists(url))

        app.confirmDeleteFile()

        XCTAssertFalse(app.showDeleteFileAlert)
        XCTAssertNil(app.pendingDeleteFileURL)
        XCTAssertFalse(fs.fileExists(url))
    }

    func testDeleteFileClosesOpenTab() throws {
        let url = URL(fileURLWithPath: "/v/a.md")
        let fs = InMemoryFileSystem(files: [url: "# Body"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(url)
        XCTAssertEqual(app.tabs.count, 1)

        app.deleteFile(at: url)
        app.confirmDeleteFile()

        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testDeleteFileRemovesStandaloneEntry() throws {
        let url = URL(fileURLWithPath: "/v/a.md")
        let fs = InMemoryFileSystem(files: [url: "# Body"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(url)
        XCTAssertEqual(app.standaloneFiles.count, 1)

        app.deleteFile(at: url)
        app.confirmDeleteFile()

        XCTAssertTrue(app.standaloneFiles.isEmpty)
    }

    func testDeleteFileForgetsFavorite() throws {
        let url = URL(fileURLWithPath: "/v/a.md")
        let fs = InMemoryFileSystem(files: [url: "# Body"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(url)
        app.favorites.toggle(url)
        XCTAssertTrue(app.favorites.isFavorite(url))

        app.deleteFile(at: url)
        app.confirmDeleteFile()

        XCTAssertFalse(app.favorites.isFavorite(url))
    }

    func testDeleteFileCancelLeavesFileAlone() throws {
        let url = URL(fileURLWithPath: "/v/a.md")
        let fs = InMemoryFileSystem(files: [url: "# Body"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(url)

        app.deleteFile(at: url)
        app.cancelDeleteFile()

        XCTAssertFalse(app.showDeleteFileAlert)
        XCTAssertNil(app.pendingDeleteFileURL)
        XCTAssertTrue(fs.fileExists(url))
        XCTAssertEqual(app.tabs.count, 1)
    }

    // MARK: - File delete (dirty tab)

    func testDeleteFileWithUnsavedTabIsBlocked() throws {
        let url = URL(fileURLWithPath: "/v/a.md")
        let fs = InMemoryFileSystem(files: [url: "# Body"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(url)
        app.selectedContent = "# Edited"

        app.deleteFile(at: url)

        // Confirm is NOT raised — the delete is blocked with an error.
        XCTAssertFalse(app.showDeleteFileAlert)
        XCTAssertNil(app.pendingDeleteFileURL)
        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertEqual(dialogs.presentedErrors.first?.title, String(localized: "Cannot Delete"))
        // File and tab are untouched.
        XCTAssertTrue(fs.fileExists(url))
        XCTAssertEqual(app.tabs.count, 1)
    }

    func testDeleteFileWithDirtyTabInOtherTabAlsoBlocks() throws {
        // Open the file in one tab, switch to a different file in another
        // tab, and make the first one dirty. The delete should still be
        // blocked because edits would be lost.
        let a = URL(fileURLWithPath: "/v/a.md")
        let b = URL(fileURLWithPath: "/v/b.md")
        let fs = InMemoryFileSystem(files: [a: "A", b: "B"])
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(a)
        app.openFile(b) // now active
        // Make the first tab dirty without making it active.
        if let tabA = app.tabs.first(where: { $0.fileURL == a }) {
            tabA.content = "A-edited"
        }

        app.deleteFile(at: a)

        XCTAssertFalse(app.showDeleteFileAlert)
        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertTrue(fs.fileExists(a))
    }

    // MARK: - Folder delete

    func testDeleteFolderOpensConfirmAndRemovesFromDisk() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let fs = InMemoryFileSystem(
            files: [folder.appendingPathComponent("a.md"): "A"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)

        app.deleteFolder(at: folder)

        XCTAssertTrue(app.showDeleteFolderAlert)
        XCTAssertEqual(app.pendingDeleteFolderURL, folder)
        XCTAssertTrue(fs.fileExists(folder))

        app.confirmDeleteFolder()

        XCTAssertFalse(app.showDeleteFolderAlert)
        XCTAssertNil(app.pendingDeleteFolderURL)
        XCTAssertFalse(fs.fileExists(folder))
        XCTAssertFalse(fs.fileExists(folder.appendingPathComponent("a.md")))
    }

    func testDeleteFolderClosesTabsUnderIt() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let nested = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [nested: "# Note"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(nested) // standalone entry + tab
        XCTAssertEqual(app.tabs.count, 1)

        app.deleteFolder(at: folder)
        app.confirmDeleteFolder()

        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testDeleteFolderForgetsFavoritesUnderIt() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let nested = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [nested: "# Note"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.favorites.toggle(nested)
        app.favorites.toggle(folder)
        XCTAssertTrue(app.favorites.isFavorite(nested))
        XCTAssertTrue(app.favorites.isFavorite(folder))

        app.deleteFolder(at: folder)
        app.confirmDeleteFolder()

        XCTAssertFalse(app.favorites.isFavorite(nested))
        XCTAssertFalse(app.favorites.isFavorite(folder))
    }

    func testDeleteFolderDropsStandalonesUnderIt() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let nested = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [nested: "# Note"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(nested) // standalone + tab
        XCTAssertEqual(app.standaloneFiles.count, 1)

        app.deleteFolder(at: folder)
        app.confirmDeleteFolder()

        XCTAssertTrue(app.standaloneFiles.isEmpty)
    }

    func testDeleteFolderCancelLeavesFolderAlone() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let fs = InMemoryFileSystem(
            files: [folder.appendingPathComponent("a.md"): "A"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)

        app.deleteFolder(at: folder)
        app.cancelDeleteFolder()

        XCTAssertFalse(app.showDeleteFolderAlert)
        XCTAssertNil(app.pendingDeleteFolderURL)
        XCTAssertTrue(fs.fileExists(folder))
        XCTAssertTrue(fs.fileExists(folder.appendingPathComponent("a.md")))
    }

    // MARK: - Folder delete (dirty tab inside)

    func testDeleteFolderWithDirtyTabIsBlocked() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let nested = folder.appendingPathComponent("note.md")
        let fs = InMemoryFileSystem(
            files: [nested: "# Note"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(nested)
        app.selectedContent = "# Edited"

        app.deleteFolder(at: folder)

        // Blocked — confirm does not show, error lists the dirty file.
        XCTAssertFalse(app.showDeleteFolderAlert)
        XCTAssertNil(app.pendingDeleteFolderURL)
        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertEqual(dialogs.presentedErrors.first?.title, String(localized: "Cannot Delete"))
        XCTAssertTrue(dialogs.presentedErrors.first?.message.contains("note.md") ?? false)
        // Folder and tab survive.
        XCTAssertTrue(fs.fileExists(folder))
        XCTAssertEqual(app.tabs.count, 1)
    }

    func testDeleteFolderWithMultipleDirtyTabsIsBlockedAndListsAll() throws {
        let folder = URL(fileURLWithPath: "/v/docs")
        let a = folder.appendingPathComponent("a.md")
        let b = folder.appendingPathComponent("b.md")
        let fs = InMemoryFileSystem(
            files: [a: "A", b: "B"],
            directories: [folder]
        )
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)
        app.openFile(a)
        app.openFile(b)
        // Dirty both.
        for tab in app.tabs {
            tab.content = tab.contentOnDisk + "-edited"
        }

        app.deleteFolder(at: folder)

        XCTAssertFalse(app.showDeleteFolderAlert)
        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        let msg = dialogs.presentedErrors.first?.message ?? ""
        XCTAssertTrue(msg.contains("a.md"))
        XCTAssertTrue(msg.contains("b.md"))
    }

    // MARK: - Failure paths

    func testConfirmDeleteFileSurfacesDiskError() {
        let url = URL(fileURLWithPath: "/v/a.md")
        // No file in the FS — removeItem will throw.
        let fs = InMemoryFileSystem()
        let dialogs = DeleteTestDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs)

        // Manually set the pending state (bypassing deleteFile's pre-checks)
        // to exercise the failure path on confirm.
        app.pendingDeleteFileURL = url
        app.showDeleteFileAlert = true

        app.confirmDeleteFile()

        XCTAssertFalse(app.showDeleteFileAlert)
        XCTAssertNil(app.pendingDeleteFileURL)
        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertEqual(dialogs.presentedErrors.first?.title, String(localized: "Delete Failed"))
    }
}
