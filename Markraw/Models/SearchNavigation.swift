// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Used to request next/previous match navigation from the toolbar field down
/// to whichever search surface (WebView or editor) is currently active. The
/// value increments on each request so SwiftUI's `updateNSView`/`updateNSView`
/// diff fires even for repeated identical directions.
struct SearchNavigation: Equatable {
    enum Direction { case next, prev }
    let direction: Direction
    /// Monotonic token; changes every request so callers can detect a new
    /// request even when the direction is the same as the last one.
    var token: Int = 0
}

extension SearchNavigation {
    static let idle = SearchNavigation(direction: .next, token: 0)
}