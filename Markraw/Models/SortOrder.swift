// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - Sort Order

enum SortOrder: String, CaseIterable {
    case nameAscending
    case nameDescending
    case dateNewest
    case dateOldest

    var label: String {
        switch self {
        case .nameAscending: return String(localized: "Name (A → Z)", comment: "Sort order: by name, ascending")
        case .nameDescending: return String(localized: "Name (Z → A)", comment: "Sort order: by name, descending")
        case .dateNewest: return String(localized: "Date (Newest)", comment: "Sort order: by modification date, newest first")
        case .dateOldest: return String(localized: "Date (Oldest)", comment: "Sort order: by modification date, oldest first")
        }
    }

    var icon: String {
        switch self {
        case .nameAscending: return "textformat.size.smaller"
        case .nameDescending: return "textformat.size.larger"
        case .dateNewest: return "calendar.badge.clock"
        case .dateOldest: return "calendar"
        }
    }
}
