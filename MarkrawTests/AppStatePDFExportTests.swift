// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// Scripted DialogService that hands back a canned PDF destination.
private final class FakePDFDialogService: DialogService {
    var pdfSaveURLResult: URL?
    var htmlSaveURLResult: URL?
    private(set) var presentedErrors: [(title: String, message: String)] = []
    /// Options the "user" leaves in the panel; nil keeps the ones offered.
    var pdfOptionsResult: PDFExportOptions?
    private(set) var pdfSuggestedNames: [String] = []
    private(set) var pdfOfferedOptions: [PDFExportOptions] = []
    private(set) var htmlSuggestedNames: [String] = []

    func chooseOpenFiles() -> [URL] { [] }
    func chooseOpenFolders() -> [URL] { [] }
    func chooseSaveURL(title: String, suggestedName: String) -> URL? { nil }
    func choosePDFSaveURL(suggestedName: String, options: PDFExportOptions) -> (url: URL, options: PDFExportOptions)? {
        pdfSuggestedNames.append(suggestedName)
        pdfOfferedOptions.append(options)
        return pdfSaveURLResult.map { ($0, pdfOptionsResult ?? options) }
    }
    func chooseHTMLSaveURL(suggestedName: String) -> URL? {
        htmlSuggestedNames.append(suggestedName)
        return htmlSaveURLResult
    }
    func promptForName(title: String, message: String, defaultName: String, confirmLabel: String) -> String? { nil }
    func confirm(title: String, message: String, confirmLabel: String, isDestructive: Bool) -> Bool { true }
    func presentError(title: String, message: String) { presentedErrors.append((title, message)) }
}

/// PDF renderer fake — returns canned bytes (or an error) synchronously and
/// records what it was asked to render.
private final class FakePDFRenderer: PDFRenderer {
    var result: Result<Data, Error>
    private(set) var renderCount = 0
    private(set) var lastHTML: String?
    private(set) var lastOptions: PDFExportOptions?

    init(result: Result<Data, Error> = .success(Data("%PDF-FAKE".utf8))) {
        self.result = result
    }

    func renderPDF(html: String,
                   baseDirectory: URL?,
                   readableRoot: URL?,
                   options: PDFExportOptions,
                   completion: @escaping (Result<Data, Error>) -> Void) {
        renderCount += 1
        lastHTML = html
        lastOptions = options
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
                 settings: SettingsStore(defaults: defaults),
                 favorites: isolatedFavorites())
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

    /// Opens a document, exports it and returns what the dialog was offered
    /// and what the renderer got.
    private func export(configure: (SettingsStore, FakePDFDialogService) -> Void = { _, _ in })
        -> (offered: PDFExportOptions?, rendered: PDFExportOptions?, html: String?, settings: SettingsStore) {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let settings = SettingsStore(defaults: defaults)
        let dialogs = FakePDFDialogService(); dialogs.pdfSaveURLResult = URL(fileURLWithPath: "/v/out.pdf")
        configure(settings, dialogs)
        let renderer = FakePDFRenderer()
        let app = makeApp(fs: InMemoryFileSystem(files: [src: "# Hi"]), dialogs: dialogs, renderer: renderer)
        app.openFile(src)
        app.exportToPDF()
        return (dialogs.pdfOfferedOptions.first, renderer.lastOptions, renderer.lastHTML, settings)
    }

    func testPDFThemeDefaultsToSelectedLightTheme() {
        defaults.set(MarkdownTheme.solarizedLight.rawValue, forKey: "markdownTheme")
        let result = export()
        XCTAssertEqual(result.offered?.theme, .solarizedLight)
        XCTAssertEqual(result.rendered?.theme, .solarizedLight)
        XCTAssertTrue(result.html?.contains(MarkdownTheme.solarizedLight.colors.background) == true)
    }

    func testPDFThemeFallsBackToGitHubLightForDarkOrAutoTheme() {
        defaults.set(MarkdownTheme.dracula.rawValue, forKey: "markdownTheme")
        XCTAssertEqual(export().rendered?.theme, .githubLight)
        defaults.set(MarkdownTheme.auto.rawValue, forKey: "markdownTheme")
        XCTAssertEqual(export().rendered?.theme, .githubLight)
    }

    // The export theme setting (dark here) is for HTML export only.
    func testPDFIgnoresExportThemeSetting() {
        let result = export { settings, _ in settings.exportTheme = .fixed(.dracula) }
        XCTAssertEqual(result.rendered?.theme, .githubLight)
        XCTAssertFalse(result.html?.contains(#"data-color-mode="dark""#) == true)
    }

    func testChosenOptionsReachRendererAndAreRemembered() {
        let chosen = PDFExportOptions(theme: .oneLight, paperSize: .letter, margins: .wide, pageNumbers: true, textSize: 14)
        let result = export { _, dialogs in dialogs.pdfOptionsResult = chosen }
        XCTAssertEqual(result.rendered, chosen)
        XCTAssertEqual(result.settings.pdfExportOptions, chosen)
        // The next export's panel starts from them.
        XCTAssertEqual(export().offered, chosen)
    }

    // The PDF's text size is its own option, never the preview's font size.
    func testTextSizeComesFromOptionsNotPreviewFontSize() {
        let byDefault = export { settings, _ in settings.previewFontSize = 20 }
        XCTAssertEqual(byDefault.rendered?.textSize, 12)
        XCTAssertTrue(byDefault.html?.contains("font-size: 12px;") == true)
        XCTAssertFalse(byDefault.html?.contains("font-size: 20px;") == true)

        var chosen = PDFExportOptions.a4Plain
        chosen.textSize = 10
        let small = export { _, dialogs in dialogs.pdfOptionsResult = chosen }
        XCTAssertTrue(small.html?.contains("font-size: 10px;") == true)
        XCTAssertEqual(small.settings.pdfExportOptions.textSize, 10)
    }

    func testStoredTextSizeOutsideTheListIsIgnored() {
        defaults.set(48, forKey: "pdfExportTextSize")
        XCTAssertEqual(SettingsStore(defaults: defaults).pdfExportOptions.textSize, 12)
    }

    func testCancelledExportDoesNotChangeRememberedOptions() {
        let before = SettingsStore(defaults: defaults).pdfExportOptions
        let result = export { _, dialogs in
            dialogs.pdfSaveURLResult = nil
            dialogs.pdfOptionsResult = PDFExportOptions(theme: .oneLight, paperSize: .letter, margins: .wide, pageNumbers: true)
        }
        XCTAssertEqual(result.settings.pdfExportOptions, before)
        XCTAssertNil(defaults.object(forKey: "pdfExportTheme"))
    }

    // A dark theme can't get through, even from a dialog that returns one.
    func testDarkThemeFromDialogIsReplaced() {
        let result = export { _, dialogs in
            dialogs.pdfOptionsResult = PDFExportOptions(theme: .dracula, paperSize: .a4, margins: .normal, pageNumbers: false)
        }
        XCTAssertEqual(result.rendered?.theme, .githubLight)
        XCTAssertEqual(result.settings.pdfExportOptions.theme, .githubLight)
    }

    func testStoredDarkThemeIsIgnored() {
        defaults.set(MarkdownTheme.dracula.rawValue, forKey: "pdfExportTheme")
        XCTAssertEqual(SettingsStore(defaults: defaults).pdfExportOptions.theme, .githubLight)
    }

    // The save panel's options view hands back what it was given, and falls
    // back to the first light theme for one it doesn't list.
    func testOptionsViewRoundTripsOptions() {
        let options = PDFExportOptions(theme: .ayuLight, paperSize: .letter, margins: .narrow, pageNumbers: true, textSize: 10)
        XCTAssertEqual(PDFExportOptionsView(options: options).options, options)
        let dark = PDFExportOptions(theme: .dracula, paperSize: .a4, margins: .normal, pageNumbers: false)
        XCTAssertEqual(PDFExportOptionsView(options: dark).options.theme, PDFExportOptions.lightThemes.first)
    }

    func testLightThemesListHasNoDarkThemeAndNoAuto() {
        let themes = PDFExportOptions.lightThemes
        XCTAssertFalse(themes.isEmpty)
        XCTAssertTrue(themes.contains(.githubLight))
        XCTAssertFalse(themes.contains(.auto))
        XCTAssertTrue(themes.allSatisfy { !$0.colors.isDark })
        XCTAssertEqual(Set(themes), Set(MarkdownTheme.allCases.filter { $0 != .auto && !$0.colors.isDark }))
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

    // MARK: - HTML export

    func testExportHTMLWritesStandalonePageToChosenDestination() throws {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.html")
        let fs = InMemoryFileSystem(files: [src: "# Heading"])
        let dialogs = FakePDFDialogService(); dialogs.htmlSaveURLResult = dst
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: FakePDFRenderer())
        app.openFile(src)

        app.exportToHTML()

        let html = try fs.read(dst)
        XCTAssertTrue(html.contains("<!DOCTYPE html>"))
        XCTAssertTrue(html.contains("markdown-body"))
        // Standalone mode must NOT include the WKWebView link-interception bridge,
        // so links work natively in a browser.
        XCTAssertFalse(html.contains("messageHandlers.linkClick"))
        // Theme is pinned for browser viewing.
        XCTAssertTrue(html.contains("color-scheme"))
        XCTAssertTrue(dialogs.presentedErrors.isEmpty)
    }

    // Both exports follow Settings > Content > Show front matter.
    func testExportsFollowTheFrontMatterSetting() throws {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.html")
        let fs = InMemoryFileSystem(files: [src: "---\ntitle: Secret Title\n---\n# Heading"])
        let dialogs = FakePDFDialogService()
        dialogs.htmlSaveURLResult = dst
        dialogs.pdfSaveURLResult = URL(fileURLWithPath: "/v/out.pdf")
        let renderer = FakePDFRenderer()
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: renderer)
        app.openFile(src)

        app.exportToHTML()
        app.exportToPDF()
        XCTAssertTrue(try fs.read(dst).contains("Secret Title"))
        XCTAssertTrue(renderer.lastHTML?.contains("Secret Title") ?? false)

        defaults.set(false, forKey: SettingsStore.showFrontMatterKey)
        app.exportToHTML()
        app.exportToPDF()
        XCTAssertFalse(try fs.read(dst).contains("Secret Title"))
        XCTAssertFalse(renderer.lastHTML?.contains("Secret Title") ?? true)
    }

    func testExportHTMLSuggestsSourceNameWithHTMLExtension() {
        let src = URL(fileURLWithPath: "/v/My Doc.md")
        let fs = InMemoryFileSystem(files: [src: "# Hi"])
        let dialogs = FakePDFDialogService(); dialogs.htmlSaveURLResult = nil // cancel
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: FakePDFRenderer())
        app.openFile(src)

        app.exportToHTML()

        XCTAssertEqual(dialogs.htmlSuggestedNames, ["My Doc.html"])
    }

    func testExportHTMLCancelledWritesNothing() throws {
        let src = URL(fileURLWithPath: "/v/notes.md")
        let dst = URL(fileURLWithPath: "/v/out.html")
        let fs = InMemoryFileSystem(files: [src: "# Hi"])
        let dialogs = FakePDFDialogService(); dialogs.htmlSaveURLResult = nil
        let app = makeApp(fs: fs, dialogs: dialogs, renderer: FakePDFRenderer())
        app.openFile(src)

        app.exportToHTML()

        XCTAssertThrowsError(try fs.read(dst))
    }

    func testExportHTMLWithNoOpenFileDoesNothing() {
        let dialogs = FakePDFDialogService(); dialogs.htmlSaveURLResult = URL(fileURLWithPath: "/v/out.html")
        let app = makeApp(fs: InMemoryFileSystem(), dialogs: dialogs, renderer: FakePDFRenderer())

        app.exportToHTML()

        XCTAssertTrue(dialogs.htmlSuggestedNames.isEmpty)
    }
}
