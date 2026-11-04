// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Preview

struct MarkdownPreviewView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    let searchQuery: String
    var searchNavigation: SearchNavigation = .idle
    var onMatchUpdate: ((Int, Int) -> Void)? = nil
    @AppStorage("contentMaxWidth") private var contentMaxWidth: Double = 980
    @AppStorage("imageMaxWidth") private var imageMaxWidth: Double = 100
    @AppStorage("previewFontSize") private var previewFontSize: Double = 16

    var body: some View {
        MarkdownWebView(
            markdown: appState.selectedContent,
            themeColors: themeColors,
            searchQuery: searchQuery,
            searchNavigation: searchNavigation,
            currentFileURL: appState.selectedFileURL,
            readableRoot: appState.selectedFileURL.map { appState.previewReadableRoot(for: $0) },
            contentMaxWidth: contentMaxWidth,
            imageMaxWidth: imageMaxWidth,
            fontSize: previewFontSize,
            scrollToText: appState.pendingScrollText,
            onLocalMdLink: { relativePath in
                appState.navigateToLocalMdFile(relativePath: relativePath)
            },
            onWebViewReady: { webView in
                appState.webView = webView
            },
            onScrollConsumed: {
                appState.pendingScrollText = nil
            },
            onMatchUpdate: onMatchUpdate
        )
        .onChange(of: appState.scrollToAnchor) { anchor in
            guard let anchor, !anchor.isEmpty else { return }
            appState.scrollToWebView(anchor: anchor)
            DispatchQueue.main.async { appState.scrollToAnchor = nil }
        }
    }
}
