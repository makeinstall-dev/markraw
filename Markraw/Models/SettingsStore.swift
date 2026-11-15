// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Combine

/// Typed, centralized access to the user settings that `AppState` depends on.
/// Backed by `UserDefaults` (injectable so tests can use an isolated suite).
/// Views that bind these keys with `@AppStorage` stay in sync because the
/// production store reads/writes the same keys in `.standard`.
@MainActor
final class SettingsStore: ObservableObject {

    nonisolated static let defaultExcludedFolders = ".git, .svn, .hg, .DS_Store, .Spotlight-V100, .Trashes, node_modules, .next, bower_components, build, dist, .build, DerivedData, Pods, Carthage, __pycache__, .venv, venv, .tox, target, .gradle"

    private enum Key {
        static let excludedFolders = "excludedFolders"
        static let sortOrder = "sortOrder"
        static let showAllFiles = "showAllFiles"
        static let editorFontSize = "editorFontSize"
        static let previewFontSize = "previewFontSize"
        static let appTheme = "appTheme"
        static let markdownTheme = "markdownTheme"
        static let contentMaxWidth = "contentMaxWidth"
        static let imageMaxWidth = "imageMaxWidth"
        static let exportTheme = "exportTheme"
        static let reopenWindowsAtLaunch = "reopenWindowsAtLaunch"
        static let showFrontMatter = "showFrontMatter"
        static let pdfTheme = "pdfExportTheme"
        static let pdfPaperSize = "pdfExportPaperSize"
        static let pdfMargins = "pdfExportMargins"
        static let pdfPageNumbers = "pdfExportPageNumbers"
        static let pdfTextSize = "pdfExportTextSize"
    }

    /// Defaults must match the `@AppStorage` defaults declared in the views so
    /// the store and the bound controls agree when the key is absent.
    static let defaultEditorFontSize = 13.0
    static let defaultPreviewFontSize = 16.0
    static let defaultContentMaxWidth = 980.0
    static let defaultImageMaxWidth = 100.0
    /// The key the General tab's toggle binds with `@AppStorage`.
    nonisolated static let reopenWindowsAtLaunchKey = Key.reopenWindowsAtLaunch
    /// The key the preview and the Content tab bind with `@AppStorage`.
    nonisolated static let showFrontMatterKey = Key.showFrontMatter

    private let defaults: UserDefaults

    init(defaults: UserDefaults = LaunchMode.defaults) {
        self.defaults = defaults
    }

    // MARK: - Excluded folders

    var excludedFoldersRaw: String {
        get { defaults.string(forKey: Key.excludedFolders) ?? Self.defaultExcludedFolders }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.excludedFolders) }
    }

    /// Parsed set of folder names to skip during scanning.
    var excludedFolders: Set<String> {
        Set(excludedFoldersRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty })
    }

    // MARK: - Sort order

    var sortOrder: SortOrder {
        get { SortOrder(rawValue: defaults.string(forKey: Key.sortOrder) ?? SortOrder.nameAscending.rawValue) ?? .nameAscending }
        set { objectWillChange.send(); defaults.set(newValue.rawValue, forKey: Key.sortOrder) }
    }

    // MARK: - Show all files

    var showAllFiles: Bool {
        get { defaults.bool(forKey: Key.showAllFiles) } // absent → false, matching @AppStorage default
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.showAllFiles) }
    }

    // MARK: - Front matter

    /// Whether a document's front matter is shown as a table above it, in the
    /// preview and in PDF and HTML export. Absent → true.
    var showFrontMatter: Bool {
        get { defaults.object(forKey: Key.showFrontMatter) as? Bool ?? true }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.showFrontMatter) }
    }

    // MARK: - Font sizes

    /// Editor (edit-mode) base font size in points. Absent → the default.
    var editorFontSize: Double {
        get { defaults.object(forKey: Key.editorFontSize) as? Double ?? Self.defaultEditorFontSize }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.editorFontSize) }
    }

    /// Preview (rendered HTML) base font size in points. Absent → the default.
    var previewFontSize: Double {
        get { defaults.object(forKey: Key.previewFontSize) as? Double ?? Self.defaultPreviewFontSize }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.previewFontSize) }
    }

    // MARK: - Themes & layout (read-only here; set via @AppStorage in the views)

    /// App appearance theme. Read for resolving the export theme.
    var appTheme: AppTheme {
        AppTheme(rawValue: defaults.string(forKey: Key.appTheme) ?? AppTheme.auto.rawValue) ?? .auto
    }

    /// On-screen markdown theme. Read for resolving the export themes.
    var markdownTheme: MarkdownTheme {
        MarkdownTheme(rawValue: defaults.string(forKey: Key.markdownTheme) ?? MarkdownTheme.auto.rawValue) ?? .auto
    }

    /// Rendered content max width in points (0 == full width). Not applied in
    /// print, so PDF export fills the page between its margins.
    var contentMaxWidth: Double {
        defaults.object(forKey: Key.contentMaxWidth) as? Double ?? Self.defaultContentMaxWidth
    }

    /// Image max width percentage applied in the rendered HTML.
    var imageMaxWidth: Double {
        defaults.object(forKey: Key.imageMaxWidth) as? Double ?? Self.defaultImageMaxWidth
    }

    // MARK: - Session restore

    /// Reopen the windows, folders and tabs of the last session at launch.
    /// Absent → on.
    var reopenWindowsAtLaunch: Bool {
        get { defaults.object(forKey: Key.reopenWindowsAtLaunch) as? Bool ?? true }
        set { objectWillChange.send(); defaults.set(newValue, forKey: Key.reopenWindowsAtLaunch) }
    }

    /// Theme used when exporting to HTML. Defaults to following the selected
    /// markdown theme. (PDF export has its own, light-only theme in
    /// `pdfExportOptions`.)
    var exportTheme: ExportTheme {
        get { ExportTheme(rawValue: defaults.string(forKey: Key.exportTheme) ?? ExportTheme.matchSelected.rawValue) ?? .matchSelected }
        set { objectWillChange.send(); defaults.set(newValue.rawValue, forKey: Key.exportTheme) }
    }

    // MARK: - PDF export options

    /// The options last chosen in the Export as PDF save panel. Absent keys
    /// fall back to: the selected Markdown theme if it's a light one (else
    /// GitHub Light), the system's paper size, normal margins, no page numbers, 12 pt text.
    /// A stored theme that isn't a light one is ignored.
    var pdfExportOptions: PDFExportOptions {
        get {
            let storedTheme = defaults.string(forKey: Key.pdfTheme).flatMap(MarkdownTheme.init(rawValue:))
            let theme = storedTheme.flatMap { PDFExportOptions.lightThemes.contains($0) ? $0 : nil }
                ?? PDFExportOptions.defaultTheme(selected: markdownTheme)
            return PDFExportOptions(
                theme: theme,
                paperSize: defaults.string(forKey: Key.pdfPaperSize).flatMap(PDFExportOptions.PaperSize.init(rawValue:)) ?? .systemDefault,
                margins: defaults.string(forKey: Key.pdfMargins).flatMap(PDFExportOptions.Margins.init(rawValue:)) ?? .normal,
                pageNumbers: defaults.bool(forKey: Key.pdfPageNumbers),
                textSize: (defaults.object(forKey: Key.pdfTextSize) as? Int)
                    .flatMap { PDFExportOptions.textSizes.contains($0) ? $0 : nil } ?? PDFExportOptions.defaultTextSize)
        }
        set {
            objectWillChange.send()
            defaults.set(newValue.theme.rawValue, forKey: Key.pdfTheme)
            defaults.set(newValue.paperSize.rawValue, forKey: Key.pdfPaperSize)
            defaults.set(newValue.margins.rawValue, forKey: Key.pdfMargins)
            defaults.set(newValue.pageNumbers, forKey: Key.pdfPageNumbers)
            defaults.set(newValue.textSize, forKey: Key.pdfTextSize)
        }
    }
}
