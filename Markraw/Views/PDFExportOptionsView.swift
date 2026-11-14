// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

/// The Export as PDF save panel's accessory view: theme (light themes only),
/// paper size, margins, text size and page numbers.
final class PDFExportOptionsView: NSView {
    private let themes = PDFExportOptions.lightThemes
    private let themePopUp = NSPopUpButton()
    private let paperPopUp = NSPopUpButton()
    private let marginsPopUp = NSPopUpButton()
    private let textSizePopUp = NSPopUpButton()
    private let pageNumbersCheckbox = NSButton(
        checkboxWithTitle: String(localized: "Page Numbers", comment: "Checkbox in the Export as PDF save panel: number every page of the PDF"),
        target: nil, action: nil)

    init(options: PDFExportOptions) {
        super.init(frame: .zero)

        themePopUp.addItems(withTitles: themes.map(\.label))
        themePopUp.selectItem(at: themes.firstIndex(of: options.theme) ?? 0)
        paperPopUp.addItems(withTitles: PDFExportOptions.PaperSize.allCases.map(\.label))
        paperPopUp.selectItem(at: PDFExportOptions.PaperSize.allCases.firstIndex(of: options.paperSize) ?? 0)
        marginsPopUp.addItems(withTitles: PDFExportOptions.Margins.allCases.map(\.label))
        marginsPopUp.selectItem(at: PDFExportOptions.Margins.allCases.firstIndex(of: options.margins) ?? 0)
        textSizePopUp.addItems(withTitles: PDFExportOptions.textSizes.map(PDFExportOptions.textSizeLabel))
        textSizePopUp.selectItem(at: PDFExportOptions.textSizes.firstIndex(of: options.textSize)
            ?? PDFExportOptions.textSizes.firstIndex(of: PDFExportOptions.defaultTextSize) ?? 0)
        pageNumbersCheckbox.state = options.pageNumbers ? .on : .off
        // For the UI tests (MarkrawScreenshots/PDFExportUITests.swift).
        themePopUp.setAccessibilityIdentifier("pdf-export-theme")
        paperPopUp.setAccessibilityIdentifier("pdf-export-paper-size")
        marginsPopUp.setAccessibilityIdentifier("pdf-export-margins")
        textSizePopUp.setAccessibilityIdentifier("pdf-export-text-size")
        pageNumbersCheckbox.setAccessibilityIdentifier("pdf-export-page-numbers")

        let caption = NSTextField(labelWithString: String(localized: "PDF export uses light themes only.", comment: "Caption under the Theme pop-up in the Export as PDF save panel"))
        caption.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        caption.textColor = .secondaryLabelColor
        caption.setAccessibilityIdentifier("pdf-export-theme-caption")

        let grid = NSGridView(views: [
            [Self.label(String(localized: "Theme:", comment: "Label of the theme pop-up in the Export as PDF save panel")), themePopUp],
            [NSGridCell.emptyContentView, caption],
            [Self.label(String(localized: "Paper Size:", comment: "Label of the paper size pop-up in the Export as PDF save panel")), paperPopUp],
            [Self.label(String(localized: "Margins:", comment: "Label of the page margins pop-up in the Export as PDF save panel")), marginsPopUp],
            [Self.label(String(localized: "Text Size:", comment: "Label of the text size pop-up in the Export as PDF save panel")), textSizePopUp],
            [NSGridCell.emptyContentView, pageNumbersCheckbox]
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.rowSpacing = 8
        grid.columnSpacing = 8
        grid.translatesAutoresizingMaskIntoConstraints = false
        addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            grid.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
            grid.centerXAnchor.constraint(equalTo: centerXAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The options as the controls show them.
    var options: PDFExportOptions {
        PDFExportOptions(
            theme: themes[max(themePopUp.indexOfSelectedItem, 0)],
            paperSize: PDFExportOptions.PaperSize.allCases[max(paperPopUp.indexOfSelectedItem, 0)],
            margins: PDFExportOptions.Margins.allCases[max(marginsPopUp.indexOfSelectedItem, 0)],
            pageNumbers: pageNumbersCheckbox.state == .on,
            textSize: PDFExportOptions.textSizes[max(textSizePopUp.indexOfSelectedItem, 0)])
    }

    private static func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.alignment = .right
        return field
    }
}
