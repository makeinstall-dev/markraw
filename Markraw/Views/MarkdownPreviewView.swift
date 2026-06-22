// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Preview

struct MarkdownPreviewView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    let searchQuery: String
    @AppStorage("contentMaxWidth") private var contentMaxWidth: Double = 980
    @AppStorage("imageMaxWidth") private var imageMaxWidth: Double = 100

    var body: some View {
        MarkdownWebView(
            markdown: appState.selectedContent,
            themeColors: themeColors,
            searchQuery: searchQuery,
            currentFileURL: appState.selectedFileURL,
            contentMaxWidth: contentMaxWidth,
            imageMaxWidth: imageMaxWidth,
            onLocalMdLink: { relativePath in
                appState.navigateToLocalMdFile(relativePath: relativePath)
            },
            onWebViewReady: { webView in
                appState.webView = webView
            }
        )
        .onChange(of: appState.scrollToAnchor) { anchor in
            guard let anchor, !anchor.isEmpty else { return }
            appState.scrollToWebView(anchor: anchor)
            DispatchQueue.main.async { appState.scrollToAnchor = nil }
        }
    }
}
