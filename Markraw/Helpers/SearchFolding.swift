// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// The comparison options every search surface uses: matching ignores case
/// and diacritics ("volatil" finds "volátil" and vice versa), consistent with
/// Spotlight/Safari-style document search. The JS matcher in `HTMLRenderer`
/// implements the equivalent fold (NFD + combining-mark strip + lowercase),
/// so preview and editor report the same match counts in split mode.
extension String {
    static let searchFoldingOptions: CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Case/diacritic-insensitive containment — the filter-style check used
    /// where no match range is needed (sidebar filter).
    func searchContains(_ needle: String) -> Bool {
        range(of: needle, options: Self.searchFoldingOptions) != nil
    }

    /// A folded copy for equality/prefix scoring (Quick Open). Locale-independent
    /// so results don't shift with the user's locale.
    var searchFolded: String {
        folding(options: Self.searchFoldingOptions, locale: nil)
    }
}
