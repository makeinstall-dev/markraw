// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit
import UniformTypeIdentifiers

/// Abstraction over the AppKit modal dialogs the app uses (open/save panels,
/// name prompts, error alerts). Keeping these behind a protocol lets the
/// state layer be unit-tested with a scripted fake instead of popping real,
/// blocking modal windows.
protocol DialogService {
    func chooseOpenFiles() -> [URL]
    func chooseOpenFolders() -> [URL]
    func chooseSaveURL(title: String, suggestedName: String) -> URL?
    /// Ask where to save a PDF export. The panel also offers the export
    /// options, starting from `options`; returns the destination with the
    /// options as the user left them, or nil on cancel.
    func choosePDFSaveURL(suggestedName: String, options: PDFExportOptions) -> (url: URL, options: PDFExportOptions)?
    func chooseHTMLSaveURL(suggestedName: String) -> URL?
    /// Show an `NSAlert` with a single text field accessory. Returns the
    /// entered name (trimmed, non-empty) on confirm, or nil on cancel.
    /// `confirmLabel` is the text on the confirm button (e.g. "Create" or
    /// "Rename" — historically the same as the dialog title).
    func promptForName(title: String, message: String, defaultName: String, confirmLabel: String) -> String?
    /// Show a confirm/dismiss `NSAlert` with a customizable confirm button
    /// label. Returns true on confirm, false on cancel. Use `isDestructive:
    /// true` for irreversible actions (delete) so the button can render in
    /// the destructive accent.
    func confirm(title: String, message: String, confirmLabel: String, isDestructive: Bool) -> Bool
    func presentError(title: String, message: String)
}

/// Remembers the last-used directory per panel purpose, so open panels reopen
/// where you last opened and save/export panels reopen where you last saved —
/// independently (AppKit's built-in memory is a single shared location, which
/// makes the two interfere). Pure and testable: directory existence is injected.
struct PanelDirectoryMemory {
    /// The two memories: `open` for open panels, `save` for every save/export
    /// panel (Save As, New File, Export PDF/HTML).
    enum Bucket: String {
        case open = "lastOpenDirectory"
        case save = "lastSaveDirectory"
    }

    let defaults: UserDefaults
    /// Returns whether a path is an existing directory. Injected for tests.
    var directoryExists: (String) -> Bool = { path in
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }

    /// The remembered directory for `bucket`, or nil if unset or no longer a
    /// directory (e.g. it was deleted), in which case the panel uses its default.
    func directory(for bucket: Bucket) -> URL? {
        guard let path = defaults.string(forKey: bucket.rawValue), directoryExists(path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Remember `url`'s containing directory for `bucket`.
    func remember(_ url: URL, for bucket: Bucket) {
        defaults.set(url.deletingLastPathComponent().path, forKey: bucket.rawValue)
    }
}

/// Production implementation backed by `NSOpenPanel` / `NSSavePanel` / `NSAlert`.
struct LiveDialogService: DialogService {

    private let memory: PanelDirectoryMemory
    private let defaults: UserDefaults

    init(defaults: UserDefaults = LaunchMode.defaults) {
        self.memory = PanelDirectoryMemory(defaults: defaults)
        self.defaults = defaults
    }

    /// Panels and alerts are windows of their own, which the app theme
    /// (applied per window) doesn't reach: without this they follow the
    /// system's appearance, e.g. a dark save panel over a light Markraw.
    /// Read each time, so a theme change applies to the next dialog.
    private var appAppearance: NSAppearance? {
        AppTheme.stored(in: defaults).nsAppearance
    }

    private var markdownType: UTType? { UTType(filenameExtension: "md") }

    func chooseOpenFiles() -> [URL] {
        let panel = NSOpenPanel()
        panel.appearance = appAppearance
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if let mdType = markdownType { panel.allowedContentTypes = [mdType] }
        if let dir = memory.directory(for: .open) { panel.directoryURL = dir }
        guard panel.runModal() == .OK else { return [] }
        if let first = panel.urls.first { memory.remember(first, for: .open) }
        return panel.urls
    }

    func chooseOpenFolders() -> [URL] {
        let panel = NSOpenPanel()
        panel.appearance = appAppearance
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        if let dir = memory.directory(for: .open) { panel.directoryURL = dir }
        guard panel.runModal() == .OK else { return [] }
        if let first = panel.urls.first { memory.remember(first, for: .open) }
        return panel.urls
    }

    func chooseSaveURL(title: String, suggestedName: String) -> URL? {
        let panel = NSSavePanel()
        panel.appearance = appAppearance
        panel.title = title
        panel.nameFieldStringValue = suggestedName
        if let mdType = markdownType { panel.allowedContentTypes = [mdType] }
        if let dir = memory.directory(for: .save) { panel.directoryURL = dir }
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        memory.remember(url, for: .save)
        return url
    }

    func choosePDFSaveURL(suggestedName: String, options: PDFExportOptions) -> (url: URL, options: PDFExportOptions)? {
        let panel = NSSavePanel()
        panel.appearance = appAppearance
        panel.title = String(localized: "Export as PDF", comment: "Save panel title when exporting the current document to PDF; also the Export as PDF line in the Keyboard Shortcuts window")
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [.pdf]
        if let dir = memory.directory(for: .save) { panel.directoryURL = dir }
        let optionsView = PDFExportOptionsView(options: options)
        panel.accessoryView = optionsView
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        memory.remember(url, for: .save)
        return (url, optionsView.options)
    }

    func chooseHTMLSaveURL(suggestedName: String) -> URL? {
        let panel = NSSavePanel()
        panel.appearance = appAppearance
        panel.title = String(localized: "Export as HTML", comment: "Save panel title when exporting the current document to HTML")
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [.html]
        if let dir = memory.directory(for: .save) { panel.directoryURL = dir }
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        memory.remember(url, for: .save)
        return url
    }

    func promptForName(title: String, message: String, defaultName: String, confirmLabel: String) -> String? {
        let alert = NSAlert()
        alert.window.appearance = appAppearance
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: confirmLabel)
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Cancel button"))

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        input.stringValue = defaultName
        alert.accessoryView = input
        alert.window.initialFirstResponder = input

        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = input.stringValue.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    func confirm(title: String, message: String, confirmLabel: String, isDestructive: Bool) -> Bool {
        let alert = NSAlert()
        alert.window.appearance = appAppearance
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: confirmLabel)
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Cancel button"))
        // For destructive confirms, make Escape cancel rather than confirm
        // by assigning Escape as the key equivalent on the Cancel button.
        // This keeps the Enter key on the (default) destructive button.
        if isDestructive {
            (alert.buttons[1] as NSButton).keyEquivalent = "\u{1b}"
        }
        return alert.runModal() == .alertFirstButtonReturn
    }

    func presentError(title: String, message: String) {
        let alert = NSAlert()
        alert.window.appearance = appAppearance
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.addButton(withTitle: String(localized: "OK", comment: "Alert dismiss button"))
        alert.runModal()
    }
}
