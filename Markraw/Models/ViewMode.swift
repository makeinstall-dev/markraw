// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - View Mode

enum ViewMode: String, CaseIterable {
    case preview
    case edit
    case split

    var label: String {
        switch self {
        case .preview: return "Preview"
        case .edit: return "Edit"
        case .split: return "Split"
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
