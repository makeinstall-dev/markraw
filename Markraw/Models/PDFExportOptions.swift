// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

/// What the Export as PDF save panel lets the user choose. Stored by
/// `SettingsStore.pdfExportOptions`, so the panel reopens with the last choice.
struct PDFExportOptions: Equatable {
    enum PaperSize: String, CaseIterable, Identifiable {
        case a4
        case letter

        var id: String { rawValue }

        /// Page size in points.
        var size: CGSize {
            switch self {
            case .a4: return CGSize(width: 595.28, height: 841.89)
            case .letter: return CGSize(width: 612, height: 792)
            }
        }

        var label: String {
            switch self {
            case .a4: return String(localized: "A4", comment: "Paper size option in the Export as PDF save panel")
            case .letter: return String(localized: "US Letter", comment: "Paper size option in the Export as PDF save panel")
            }
        }

        /// Letter where the system's default paper is Letter, A4 elsewhere.
        static var systemDefault: PaperSize {
            let paper = NSPrintInfo.shared.paperSize
            let letter = PaperSize.letter.size
            let isLetter = abs(min(paper.width, paper.height) - letter.width) < 2
                && abs(max(paper.width, paper.height) - letter.height) < 2
            return isLetter ? .letter : .a4
        }
    }

    enum Margins: String, CaseIterable, Identifiable {
        case narrow
        case normal
        case wide

        var id: String { rawValue }

        /// The margin on every side, in points.
        var points: Double {
            switch self {
            case .narrow: return 36
            case .normal: return 54
            case .wide: return 72
            }
        }

        var label: String {
            switch self {
            case .narrow: return String(localized: "Narrow", comment: "Page margins option in the Export as PDF save panel")
            case .normal: return String(localized: "Normal", comment: "Page margins option in the Export as PDF save panel")
            case .wide: return String(localized: "Wide", comment: "Page margins option in the Export as PDF save panel")
            }
        }
    }

    /// Always one of `lightThemes`.
    var theme: MarkdownTheme
    var paperSize: PaperSize
    var margins: Margins
    var pageNumbers: Bool
    /// The body text size in points, one of `textSizes`. Headings and code
    /// scale with it. (In print layout a CSS pixel is a point.)
    var textSize: Int = PDFExportOptions.defaultTextSize

    static let textSizes = [9, 10, 11, 12, 13, 14, 16]
    static let defaultTextSize = 12

    static func textSizeLabel(_ size: Int) -> String {
        String(localized: "\(size) pt", comment: "Text size option in the Export as PDF save panel; the number is a font size in points")
    }

    /// The themes PDF export offers: the light ones. A dark theme leaves the
    /// page margins white, since print layout paints only the content box.
    static var lightThemes: [MarkdownTheme] {
        MarkdownTheme.allCases.filter { $0 != .auto && !$0.colors.isDark }
    }

    /// The theme to use when none was chosen yet: the selected Markdown theme
    /// if it's a light one, else GitHub Light.
    static func defaultTheme(selected: MarkdownTheme) -> MarkdownTheme {
        lightThemes.contains(selected) ? selected : .githubLight
    }
}
