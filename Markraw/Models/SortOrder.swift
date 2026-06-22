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
        case .nameAscending: return "Name (A → Z)"
        case .nameDescending: return "Name (Z → A)"
        case .dateNewest: return "Date (Newest)"
        case .dateOldest: return "Date (Oldest)"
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
