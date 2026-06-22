// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UniformTypeIdentifiers

// MARK: - Main View

struct MainView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var systemColorScheme
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.auto.rawValue
    @AppStorage("markdownTheme") private var markdownThemeRaw: String = MarkdownTheme.auto.rawValue

    private var appTheme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .auto }
    private var markdownTheme: MarkdownTheme { MarkdownTheme(rawValue: markdownThemeRaw) ?? .auto }

    private var appIsDark: Bool {
        switch appTheme {
        case .light: return false
        case .dark: return true
        case .auto: return systemColorScheme == .dark
        }
    }

    var resolvedMarkdownTheme: MarkdownTheme {
        markdownTheme.resolved(appIsDark: appIsDark)
    }

    var body: some View {
        // Always show the full workspace chrome (activity bar + sidebar +
        // toolbar). When no file is open, BrowserView's detail area shows the
        // welcome content — so the cold-start state matches the no-file state.
        BrowserView(themeColors: resolvedMarkdownTheme.colors)
            .preferredColorScheme(appTheme.colorScheme)
            .id("theme-\(appThemeRaw)-\(systemColorScheme == .dark ? "dark" : "light")")
            .frame(minWidth: 600, minHeight: 450)
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                handleFileDrop(providers, appState: appState)
                return true
            }
    }
}
