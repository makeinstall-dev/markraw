// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - View Mode

enum ViewMode: String, CaseIterable {
    case preview
    case edit
    case split

    var label: String {
        switch self {
        case .preview: return String(localized: "Preview", comment: "View-mode picker: read-only rendered markdown")
        case .edit: return String(localized: "Edit", comment: "View-mode picker: raw markdown editor")
        case .split: return String(localized: "Split", comment: "View-mode picker: editor and preview side by side")
        }
    }

    var icon: String {
        switch self {
        case .preview: return "eye"
        case .edit: return "pencil"
        case .split: return "rectangle.split.2x1"
        }
    }

    /// Cycle to the next mode: preview -> edit -> split -> preview
    var next: ViewMode {
        switch self {
        case .preview: return .edit
        case .edit: return .split
        case .split: return .preview
        }
    }
}
