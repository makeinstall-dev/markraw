// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Tab Bar View

struct TabBarView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if !appState.tabs.isEmpty {
            HStack(spacing: 0) {
                ForEach(appState.tabs) { tab in
                    TabItemView(tab: tab, isActive: tab.id == appState.activeTabID)
                }
                Spacer()
            }
            .frame(height: 34)
            .background(Color(.windowBackgroundColor))
            .overlay(Divider(), alignment: .bottom)
        }
    }
}

// MARK: - Tab Item View
// Uses two SIBLING Buttons (not nested) to avoid SwiftUI gesture conflicts.

struct TabItemView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var favoritesStore: FavoritesStore
    @ObservedObject var tab: TabState
    let isActive: Bool
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 0) {
            // Tab select button
            Button {
                appState.selectTab(tab)
            } label: {
                HStack(spacing: 6) {
                    // Orange dot for any tab with unsaved changes
                    if tab.content != tab.contentOnDisk {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                    } else {
                        Image(systemName: "doc.text")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Text(tab.fileURL.deletingPathExtension().lastPathComponent)
                        .font(.system(size: 12))
                        .lineLimit(1)

                    Text("." + tab.fileURL.pathExtension)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)

            // Close button — separate sibling, not nested
            Button {
                appState.closeTabWithCheck(tab)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(.secondary)
                    .frame(width: 16, height: 16)
                    .background(isHovered ? Color.primary.opacity(0.08) : .clear)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .opacity(isHovered || isActive ? 1 : 0)
            .padding(.trailing, 8)
            .help("Close tab")
        }
        .frame(height: 34)
        .background(isActive ? Color(.controlBackgroundColor) : Color.clear)
        .overlay(
            Rectangle()
                .fill(isActive ? Color.accentColor : .clear)
                .frame(height: 2),
            alignment: .bottom
        )
        .overlay(
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1),
            alignment: .trailing
        )
        .onHover { isHovered = $0 }
        .contextMenu {
            if favoritesStore.isFavorite(tab.fileURL) {
                Button("Remove from Favorites") { favoritesStore.removeFavorite(tab.fileURL) }
            } else {
                Button("Add to Favorites") { favoritesStore.toggle(tab.fileURL) }
            }
            Divider()
            Button("Close") { appState.closeTabWithCheck(tab) }
            Button("Close Others") { appState.closeOtherTabs(tab) }
                .disabled(appState.tabs.count <= 1)
            Button("Close All") { appState.closeAllTabs() }
        }
        .help(tab.fileURL.path)
    }
}
