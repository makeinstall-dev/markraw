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
    /// Only tracked in a UI test (see `renderStateElement`).
    @State private var renderState = "loading"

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
            onMatchUpdate: onMatchUpdate,
            onRenderState: LaunchMode.isUITest ? { renderState = $0 } : nil
        )
        .overlay(alignment: .topLeading) {
            if LaunchMode.isUITest { renderStateElement }
        }
        .onChange(of: appState.scrollToAnchor) { anchor in
            guard let anchor, !anchor.isEmpty else { return }
            appState.scrollToWebView(anchor: anchor)
            DispatchQueue.main.async { appState.scrollToAnchor = nil }
        }
    }
}

extension MarkdownPreviewView {
    /// A UI test can't read the page's DOM, so in UI-test mode the preview
    /// publishes its render state ("loading", "pending", "done") as the value
    /// of an invisible accessibility element, `preview-render-state`, that the
    /// test waits on before taking a screenshot.
    var renderStateElement: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityIdentifier("preview-render-state")
            .accessibilityValue(Text(verbatim: renderState))
    }
}
