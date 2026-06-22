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
        case .explorer: return "Explorer"
        case .search: return "Search"
        case .favorites: return "Favorites"
        }
    }
}
