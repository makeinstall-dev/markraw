// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Search in File (toolbar field)

struct SearchInFileField: View {
    @EnvironmentObject var appState: AppState
    @Binding var query: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search in file (⌘ F)", text: $query)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onExitCommand { query = ""; isFocused = false }
                .onChange(of: appState.focusInFileSearch) { focused in
                    if focused {
                        // Defer to the next runloop tick (consistent with the
                        // other search fields) so focus isn't set during the
                        // publish cycle that flipped the flag.
                        DispatchQueue.main.async {
                            isFocused = true
                            appState.focusInFileSearch = false
                        }
                    }
                }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(width: 200)
        .background(Color(.textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(isFocused ? Color.accentColor.opacity(0.8) : Color.primary.opacity(0.15), lineWidth: 1)
        )
    }
}
