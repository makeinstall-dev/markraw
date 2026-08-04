// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

// MARK: - Search in File (toolbar field)

struct SearchInFileField: View {
    @EnvironmentObject var appState: AppState
    @Binding var query: String
    var matchCount: Int = 0
    var activeMatchIndex: Int = -1
    var onNextMatch: () -> Void = {}
    var onPrevMatch: () -> Void = {}

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("Search in file (⌘ F)", text: $query)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onSubmit {
                    // Enter -> next; Shift+Enter -> previous (modifier via NSEvent).
                    if NSEvent.modifierFlags.contains(.shift) {
                        onPrevMatch()
                    } else {
                        onNextMatch()
                    }
                }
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
                // "x / N" counter (hidden until results are reported).
                if matchCount > 0 {
                    Text("\(activeMatchIndex + 1) / \(matchCount)")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                // Prev / next chevrons.
                Button(action: onPrevMatch) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .help("Previous match (⇧⏎)")

                Button(action: onNextMatch) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .help("Next match (⏎)")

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
        .frame(width: 240)
        .background(Color(.textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(isFocused ? Color.accentColor.opacity(0.8) : Color.primary.opacity(0.15), lineWidth: 1)
        )
    }
}
