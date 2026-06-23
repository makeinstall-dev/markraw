// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

// MARK: - Sidebar Panel

enum SidebarPanel: String, CaseIterable {
    case explorer
    case search
    case favorites

    var icon: String {
        switch self {
        case .explorer: return "folder"
        case .search: return "magnifyingglass"
        case .favorites: return "star"
        }
    }

    var label: String {
        switch self {
        case .explorer: return String(localized: "Explorer", comment: "Activity bar panel: file tree")
        case .search: return String(localized: "Search", comment: "Activity bar panel: search across files")
        case .favorites: return String(localized: "Favorites", comment: "Activity bar panel: favorited files")
        }
    }
}
