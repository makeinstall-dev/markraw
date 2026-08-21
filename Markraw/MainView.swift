// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Main View

struct MainView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var systemColorScheme
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.auto.rawValue
    @AppStorage("markdownTheme") private var markdownThemeRaw: String = MarkdownTheme.auto.rawValue

    private var appTheme: AppTheme { AppTheme(rawValue: appThemeRaw) ?? .auto }
    private var markdownTheme: MarkdownTheme { MarkdownTheme(rawValue: markdownThemeRaw) ?? .auto }

    private var systemIsDark: Bool {
        let appearance = NSApp?.effectiveAppearance ?? NSAppearance.currentDrawing()
        return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    private var appIsDark: Bool {
        switch appTheme {
        case .light: return false
        case .dark: return true
        case .auto: return systemIsDark
        }
    }

    private var resolvedColorScheme: ColorScheme? {
        switch appTheme {
        case .light: return .light
        case .dark: return .dark
        case .auto: return systemIsDark ? .dark : .light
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
            .frame(minWidth: 600, minHeight: 450)
            .preferredColorScheme(resolvedColorScheme)
            .id("theme-\(appThemeRaw)-\(systemIsDark ? "dark" : "light")")
            .background(WindowAppearanceSetter(appTheme: appTheme))
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                handleFileDrop(providers, appState: appState)
                return true
            }
    }
}

// MARK: - Window Appearance Setter

/// Sets the hosting `NSWindow.appearance` to match the app theme synchronously.
/// Unlike `.preferredColorScheme()` — which propagates asynchronously through
/// SwiftUI's environment — setting `NSWindow.appearance` directly ensures
/// `@Environment(\.colorScheme)` is already correct when descendant views
/// update, preventing stale-theme bugs when switching between an explicit theme
/// and `.auto` while the system appearance doesn't change (e.g. dark → auto with
/// the system already dark).
struct WindowAppearanceSetter: NSViewRepresentable {
    let appTheme: AppTheme

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { context.coordinator.apply(appTheme, to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.apply(appTheme, to: nsView.window)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        private weak var window: NSWindow?
        private var lastThemeRaw: String?

        func apply(_ appTheme: AppTheme, to window: NSWindow?) {
            guard let window else { return }

            // Pin the titlebar separator. The default `.automatic` style lets
            // AppKit infer the line from the scroll position of the content
            // below it; our content is a SwiftUI hierarchy whose detail area is
            // a WKWebView, which AppKit can't introspect, so that inference
            // drifts — the line silently disappears and the sidebar blends into
            // the titlebar. `.line` draws it unconditionally. Re-applied on
            // every update so it survives AppKit resetting window chrome.
            if window.titlebarSeparatorStyle != .line {
                window.titlebarSeparatorStyle = .line
            }

            let raw = appTheme.rawValue
            guard window !== self.window || raw != lastThemeRaw else { return }
            self.window = window
            self.lastThemeRaw = raw
            switch appTheme {
            case .auto: window.appearance = nil
            case .light: window.appearance = NSAppearance(named: .aqua)
            case .dark: window.appearance = NSAppearance(named: .darkAqua)
            }
        }
    }
}
