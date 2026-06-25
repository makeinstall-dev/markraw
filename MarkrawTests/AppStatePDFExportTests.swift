// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Scripted DialogService that hands back a canned PDF destination.
private final class FakePDFDialogService: DialogService {
    var pdfSaveURLResult: URL?
    private(set) var presentedErrors: [(title: String, message: String)] = []
    private(set) var pdfSuggestedNames: [String] = []

    func chooseOpenFiles() -> [URL] { [] }
    func chooseOpenFolders() -> [URL] { [] }
    func chooseSaveURL(title: String, suggestedName: String) -> URL? { nil }
    func choosePDFSaveURL(suggestedName: String) -> URL? {
        pdfSuggestedNames.append(suggestedName)
        return pdfSaveURLResult
    }
    func promptForName(title: String, message: String, defaultName: String) -> String? { nil }
    func presentError(title: String, message: String) { presentedErrors.append((title, message)) }
}

/// PDF renderer fake — returns canned bytes (or an error) synchronously and
/// records what it was asked to render.
private final class FakePDFRenderer: PDFRenderer {
    var result: Result<Data, Error>
    private(set) var renderCount = 0
    private(set) var lastHTML: String?
    private(set) var lastIsDark: Bool?

    init(result: Result<Data, Error> = .success(Data("%PDF-FAKE".utf8))) {
        self.result = result
    }

    func renderPDF(html: String,
                   baseDirectory: URL?,
                   width: Double,
                   isDark: Bool,
                   completion: @escaping (Result<Data, Error>) -> Void) {
        renderCount += 1
        lastHTML = html
        lastIsDark = isDark
        completion(result)
    }
}

@MainActor
final class AppStatePDFExportTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "AppStatePDFExportTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func makeApp(fs: FileSystemClient,
                         dialogs: DialogService,
                         renderer: PDFRenderer) -> AppState {
        AppState(fileSystem: fs,
                 dialogs: dialogs,
                 pdfRenderer: renderer,
                 settings: SettingsStore(defaults: defaults))
    }

    func testExportWritesRenderedPDFToChosenDestination() {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.pdf")
        let fs = InMemoryFileSystem(files: [src: "# Hi"])
        let dialogs = FakePDFDialogService(); dialogs.pdfSaveURLResult = dst
        let renderer = FakePDFRenderer(result: .success(Data("%PDF-1.7".utf8)))
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: renderer)
        app.openFile(src)

        app.exportToPDF()

        XCTAssertEqual(renderer.renderCount, 1)
        XCTAssertEqual(fs.data(at: dst), Data("%PDF-1.7".utf8))
        XCTAssertTrue(dialogs.presentedErrors.isEmpty)
    }

    func testExportSuggestsSourceNameWithPDFExtension() {
        let src = URL(fileURLWithPath: "/v/My Doc.md")
        let fs = InMemoryFileSystem(files: [src: "# Hi"])
        let dialogs = FakePDFDialogService(); dialogs.pdfSaveURLResult = nil // cancel
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: FakePDFRenderer())
        app.openFile(src)

        app.exportToPDF()

        XCTAssertEqual(dialogs.pdfSuggestedNames, ["My Doc.pdf"])
    }

    func testExportCancelledDoesNotRenderOrWrite() {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.pdf")
        let fs = InMemoryFileSystem(files: [src: "# Hi"])
        let dialogs = FakePDFDialogService(); dialogs.pdfSaveURLResult = nil
        let renderer = FakePDFRenderer()
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: renderer)
        app.openFile(src)

        app.exportToPDF()

        XCTAssertEqual(renderer.renderCount, 0)
        XCTAssertNil(fs.data(at: dst))
    }

    func testExportWithNoOpenFileDoesNothing() {
        let dialogs = FakePDFDialogService(); dialogs.pdfSaveURLResult = URL(fileURLWithPath: "/v/out.pdf")
        let renderer = FakePDFRenderer()
        let app = makeApp(fs: InMemoryFileSystem(), dialogs: dialogs, renderer: renderer)

        app.exportToPDF()

        XCTAssertEqual(renderer.renderCount, 0)
        XCTAssertTrue(dialogs.pdfSuggestedNames.isEmpty)
    }

    func testExportPassesThemeDarknessToRenderer() {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.pdf")

        // A fixed dark theme exports as dark...
        let darkStore = SettingsStore(defaults: defaults)
        darkStore.pdfExportTheme = .fixed(.dracula)
        let darkFS = InMemoryFileSystem(files: [src: "# Hi"])
        let darkDialogs = FakePDFDialogService(); darkDialogs.pdfSaveURLResult = dst
        let darkRenderer = FakePDFRenderer()
        let darkApp = makeApp(fs: darkFS, dialogs: darkDialogs, renderer: darkRenderer)
        darkApp.openFile(src)
        darkApp.exportToPDF()
        XCTAssertEqual(darkRenderer.lastIsDark, true)

        // ...and a fixed light theme exports as light, regardless of system appearance.
        let lightStore = SettingsStore(defaults: defaults)
        lightStore.pdfExportTheme = .fixed(.githubLight)
        let lightFS = InMemoryFileSystem(files: [src: "# Hi"])
        let lightDialogs = FakePDFDialogService(); lightDialogs.pdfSaveURLResult = dst
        let lightRenderer = FakePDFRenderer()
        let lightApp = makeApp(fs: lightFS, dialogs: lightDialogs, renderer: lightRenderer)
        lightApp.openFile(src)
        lightApp.exportToPDF()
        XCTAssertEqual(lightRenderer.lastIsDark, false)
    }

    func testRendererFailureSurfacesError() {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.pdf")
        let fs = InMemoryFileSystem(files: [src: "# Hi"])
        let dialogs = FakePDFDialogService(); dialogs.pdfSaveURLResult = dst
        let renderer = FakePDFRenderer(result: .failure(CocoaError(.fileWriteUnknown)))
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: renderer)
        app.openFile(src)

        app.exportToPDF()

        XCTAssertEqual(dialogs.presentedErrors.first?.title, String(localized: "Export Failed"))
        XCTAssertNil(fs.data(at: dst))
    }
}
