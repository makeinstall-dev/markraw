// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Favorites Panel (sidebar panel view)

struct FavoritesPanelView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var favoritesStore: FavoritesStore

    /// A favorite's click: the same path as the sidebar, Quick Open and
    /// global search. Unsaved edits stay in their own tab, so nothing asks.
    static func open(_ url: URL, in appState: AppState) {
        appState.selectFile(url)
    }

    private var favoriteItems: [MarkdownFileItem] {
        favoritesStore.favorites.map { url in
            // Prefer the item from an open folder/standalone (it carries
            // metadata), but fall back to the bare path so a favorite shows
            // even when its folder isn't open — it's a persistent bookmark.
            if let item = appState.standaloneFiles.first(where: { $0.url == url }) {
                return item
            }
            for folder in appState.openFolders {
                if let item = folder.files.first(where: { $0.url == url }) {
                    return item
                }
            }
            return MarkdownFileItem(url: url, relativePath: url.lastPathComponent)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Label("Favorites", systemImage: "star.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .tracking(0.5)
                Spacer()
                if !favoriteItems.isEmpty {
                    Text("\(favoriteItems.count)")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(.secondary.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 6)

            Divider()
                .padding(.horizontal, 12)

            if favoriteItems.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "star")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("No favorites yet")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                    Text("Right-click a file to add it")
                        .font(.caption)
                        .foregroundStyle(.quaternary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(favoriteItems) { item in
                        Button {
                            Self.open(item.url, in: appState)
                        } label: {
                            FavoritePanelRow(item: item, isSelected: appState.selectedFileURL == item.url)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Remove from Favorites") {
                                favoritesStore.removeFavorite(item.url)
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Match the Explorer pane background instead of the window's vibrancy.
        .background(Color(.windowBackgroundColor).overlay(Color.primary.opacity(0.04)))
    }
}

// MARK: - Favorite Panel Row

struct FavoritePanelRow: View {
    let item: MarkdownFileItem
    let isSelected: Bool
    @State private var isHovered = false

    private var parentFolderName: String {
        item.url.deletingLastPathComponent().lastPathComponent
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "star.fill")
                .font(.system(size: 12))
                .foregroundStyle(.yellow)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.url.deletingPathExtension().lastPathComponent)
                    .font(.body)
                    .lineLimit(1)
                Text(parentFolderName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isHovered ? Color.primary.opacity(0.06) : .clear)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .onHover { isHovered = $0 }
    }
}
