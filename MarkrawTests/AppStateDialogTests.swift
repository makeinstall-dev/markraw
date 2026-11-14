// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Scripted DialogService for tests — returns canned results and records errors.
private final class FakeDialogService: DialogService {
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

/// File system whose reads come from a seed but whose writes always fail.
private final class FailingWriteFileSystem: FileSystemClient {
    private let seed: [String: String]
    init(seed: [URL: String]) {
        self.seed = Dictionary(uniqueKeysWithValues: seed.map { ($0.key.path, $0.value) })
    }
    func read(_ url: URL) throws -> String {
        guard let c = seed[url.path] else { throw CocoaError(.fileReadNoSuchFile) }
        return c
    }
    func readData(_ url: URL) throws -> Data { throw CocoaError(.fileReadNoSuchFile) }
    func write(_ string: String, to url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func writeData(_ data: Data, to url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func fileExists(_ url: URL) -> Bool { seed[url.path] != nil }
    func createDirectory(_ url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func move(_ source: URL, to destination: URL) throws { throw CocoaError(.fileWriteNoPermission) }
    func removeItem(_ url: URL) throws { throw CocoaError(.fileWriteNoPermission) }
}

@MainActor
final class AppStateDialogTests: XCTestCase {

    func testOpenFilePanelOpensChosenFiles() {
        let url = URL(fileURLWithPath: "/v/a.md")
        let dialogs = FakeDialogService(); dialogs.openFilesResult = [url]
        let app = AppState(fileSystem: InMemoryFileSystem(files: [url: "# A"]), dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.openFilePanel()

        XCTAssertEqual(app.tabs.count, 1)
        XCTAssertEqual(app.selectedFileURL, url)
    }

    func testNewFileCreatesEmptyFileAndEntersEditMode() throws {
        let url = URL(fileURLWithPath: "/v/new.md")
        let fs = InMemoryFileSystem()
        let dialogs = FakeDialogService(); dialogs.saveURLResult = url
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.newFile()

        XCTAssertEqual(try fs.read(url), "")
        XCTAssertEqual(app.viewMode, .edit)
        XCTAssertEqual(app.selectedFileURL, url)
    }

    func testNewFileCancelledDoesNothing() {
        let dialogs = FakeDialogService(); dialogs.saveURLResult = nil
        let app = AppState(fileSystem: InMemoryFileSystem(), dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.newFile()

        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testSaveAsWritesEditedContentToChosenURL() throws {
        let src = URL(fileURLWithPath: "/v/a.md")
        let dst = URL(fileURLWithPath: "/v/b.md")
        let fs = InMemoryFileSystem(files: [src: "# A"])
        let dialogs = FakeDialogService()
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(src)
        app.selectedContent = "# Edited"
        dialogs.saveURLResult = dst

        app.saveAsFile()

        XCTAssertEqual(try fs.read(dst), "# Edited")
    }

    func testCreateFileInFolderWritesAndSelects() throws {
        let dir = URL(fileURLWithPath: "/v/folder")
        let fs = InMemoryFileSystem()
        let dialogs = FakeDialogService(); dialogs.promptNameResult = "notes"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.createFileInFolder(directory: dir)

        let fileURL = dir.appendingPathComponent("notes.md")
        XCTAssertEqual(try fs.read(fileURL), "")
        XCTAssertEqual(app.selectedFileURL, fileURL)
        XCTAssertEqual(app.viewMode, .edit)
    }

    func testCreateFileInFolderDuplicateShowsErrorAndDoesNotOverwrite() throws {
        let dir = URL(fileURLWithPath: "/v/folder")
        let existing = dir.appendingPathComponent("notes.md")
        let fs = InMemoryFileSystem(files: [existing: "old"])
        let dialogs = FakeDialogService(); dialogs.promptNameResult = "notes"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.createFileInFolder(directory: dir)

        XCTAssertEqual(dialogs.presentedErrors.count, 1)
        XCTAssertEqual(try fs.read(existing), "old")
        XCTAssertTrue(app.tabs.isEmpty)
    }

    func testCreateSubfolderCreatesDirectory() {
        let dir = URL(fileURLWithPath: "/v/folder")
        let fs = InMemoryFileSystem()
        let dialogs = FakeDialogService(); dialogs.promptNameResult = "sub"
        let app = AppState(fileSystem: fs, dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())

        app.createSubfolder(in: dir)

        XCTAssertTrue(fs.fileExists(dir.appendingPathComponent("sub")))
    }

    func testSaveCurrentFileErrorSurfacesViaDialog() {
        let url = URL(fileURLWithPath: "/v/a.md")
        let dialogs = FakeDialogService()
        let app = AppState(fileSystem: FailingWriteFileSystem(seed: [url: "# A"]), dialogs: dialogs, settings: isolatedSettings(), favorites: isolatedFavorites())
        app.openFile(url)
        app.selectedContent = "# Edited"

        app.saveCurrentFile()

        // The title is localized; compare against the same lookup so the test
        // is locale-independent while still asserting the "Save Failed" string.
        XCTAssertEqual(dialogs.presentedErrors.first?.title, String(localized: "Save Failed"))
        XCTAssertTrue(app.hasUnsavedChanges, "Failed save must not clear the unsaved flag")
    }
}
