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
    func choosePDFSaveURL(suggestedName: String) -> URL?
    func chooseHTMLSaveURL(suggestedName: String) -> URL?
    func promptForName(title: String, message: String, defaultName: String) -> String?
    func presentError(title: String, message: String)
}

/// Production implementation backed by `NSOpenPanel` / `NSSavePanel` / `NSAlert`.
struct LiveDialogService: DialogService {

    private var markdownType: UTType? { UTType(filenameExtension: "md") }

    func chooseOpenFiles() -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if let mdType = markdownType { panel.allowedContentTypes = [mdType] }
        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }

    func chooseOpenFolders() -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }

    func chooseSaveURL(title: String, suggestedName: String) -> URL? {
        let panel = NSSavePanel()
        panel.title = title
        panel.nameFieldStringValue = suggestedName
        if let mdType = markdownType { panel.allowedContentTypes = [mdType] }
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url
    }

    func choosePDFSaveURL(suggestedName: String) -> URL? {
        let panel = NSSavePanel()
        panel.title = String(localized: "Export as PDF", comment: "Save panel title when exporting the current document to PDF")
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [.pdf]
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url
    }

    func chooseHTMLSaveURL(suggestedName: String) -> URL? {
        let panel = NSSavePanel()
        panel.title = String(localized: "Export as HTML", comment: "Save panel title when exporting the current document to HTML")
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [.html]
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url
    }

    func promptForName(title: String, message: String, defaultName: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: String(localized: "Create", comment: "Button to confirm creating a new file/folder"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Cancel button"))

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        input.stringValue = defaultName
        alert.accessoryView = input
        alert.window.initialFirstResponder = input

        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = input.stringValue.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    func presentError(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.addButton(withTitle: String(localized: "OK", comment: "Alert dismiss button"))
        alert.runModal()
    }
}
