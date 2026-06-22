// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Table of Contents

struct TOCView: View {
    @EnvironmentObject var appState: AppState

    private var minLevel: Int {
        appState.tableOfContents.map(\.level).min() ?? 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("On This Page")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .textCase(.uppercase)
                    .tracking(0.5)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 6)

            Divider()
                .padding(.horizontal, 12)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(appState.tableOfContents) { item in
                        TOCRow(item: item, minLevel: minLevel) {
                            appState.scrollToAnchor = item.slug
                        }
                    }
                }
                .padding(.vertical, 6)
            }
        }
    }
}

struct TOCRow: View {
    let item: TOCItem
    let minLevel: Int
    let action: () -> Void
    @State private var isHovered = false

    private var indent: CGFloat {
        CGFloat(item.level - minLevel) * 14
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if item.level > minLevel {
                    Circle()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 3, height: 3)
                }
                Text(item.text)
                    .font(.system(size: 12, weight: item.level <= minLevel ? .medium : .regular))
                    .foregroundStyle(item.level <= minLevel ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .padding(.horizontal, 10)
            .padding(.leading, indent)
            .contentShape(Rectangle())
            .background(isHovered ? Color.primary.opacity(0.06) : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .padding(.horizontal, 4)
        .onHover { isHovered = $0 }
    }
}
