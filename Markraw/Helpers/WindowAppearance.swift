// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

// MARK: - App theme → window appearance

extension AppTheme {
    /// The `NSWindow.appearance` for this theme: nil (follow the system) for
    /// `.auto`.
    var appearanceName: NSAppearance.Name? {
        switch self {
        case .auto: return nil
        case .light: return .aqua
        case .dark: return .darkAqua
        }
    }

    /// The AppKit appearance for this theme, for the main windows and for
    /// windows SwiftUI doesn't reach (open/save panels, alerts). nil follows
    /// the system.
    var nsAppearance: NSAppearance? {
        appearanceName.flatMap(NSAppearance.init(named:))
    }

    /// The app theme saved in `defaults` (Settings → Appearance), `.auto` if
    /// none is.
    static func stored(in defaults: UserDefaults) -> AppTheme {
        AppTheme(rawValue: defaults.string(forKey: "appTheme") ?? "") ?? .auto
    }

    func isDark(systemIsDark: Bool) -> Bool {
        switch self {
        case .light: return false
        case .dark: return true
        case .auto: return systemIsDark
        }
    }

    /// The color scheme to request: always explicit, since
    /// `.preferredColorScheme(nil)` doesn't reliably undo an earlier explicit one.
    func resolvedColorScheme(systemIsDark: Bool) -> ColorScheme {
        isDark(systemIsDark: systemIsDark) ? .dark : .light
    }

    /// Identity of a window's themed content. It changes with the theme and,
    /// under `.auto`, with the system appearance, so the content is rebuilt and
    /// no view keeps a color resolved under the previous appearance.
    func contentIdentity(systemIsDark: Bool) -> String {
        "theme-\(rawValue)-\(systemIsDark ? "dark" : "light")"
    }

    /// Whether the system (the app's effective appearance, which Markraw never
    /// sets) is dark.
    @MainActor static var systemIsDark: Bool {
        let appearance = NSApp?.effectiveAppearance ?? NSAppearance.currentDrawing()
        return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }
}

// MARK: - Themed window content

/// Applies the app theme (`appTheme` in the app's defaults) to a window's
/// content: the window's `NSAppearance`, the SwiftUI color scheme, and a
/// content identity that rebuilds the content when either changes. Used by the
/// main windows, Settings, Help and About. A view hosted outside the scenes
/// needs `.defaultAppStorage(LaunchMode.defaults)` above it.
struct ThemedWindowContent: ViewModifier {
    /// Pins the titlebar separator line (the main windows; see
    /// `WindowAppearanceSetter`).
    var pinsTitlebarSeparator = false
    /// Read so the content updates when the system appearance changes.
    @Environment(\.colorScheme) private var environmentColorScheme
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.auto.rawValue

    func body(content: Content) -> some View {
        let appTheme = AppTheme(rawValue: appThemeRaw) ?? .auto
        let systemIsDark = AppTheme.systemIsDark
        content
            .preferredColorScheme(appTheme.resolvedColorScheme(systemIsDark: systemIsDark))
            .id(appTheme.contentIdentity(systemIsDark: systemIsDark))
            .background(WindowAppearanceSetter(appTheme: appTheme, pinsTitlebarSeparator: pinsTitlebarSeparator))
    }
}

extension View {
    func themedWindowContent(pinsTitlebarSeparator: Bool = false) -> some View {
        modifier(ThemedWindowContent(pinsTitlebarSeparator: pinsTitlebarSeparator))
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
    var pinsTitlebarSeparator = false

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [pinsTitlebarSeparator] in
            context.coordinator.apply(appTheme, to: view.window, pinsTitlebarSeparator: pinsTitlebarSeparator)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.apply(appTheme, to: nsView.window, pinsTitlebarSeparator: pinsTitlebarSeparator)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        private weak var window: NSWindow?
        private var lastThemeRaw: String?

        func apply(_ appTheme: AppTheme, to window: NSWindow?, pinsTitlebarSeparator: Bool) {
            guard let window else { return }

            // Pin the titlebar separator. The default `.automatic` style lets
            // AppKit infer the line from the scroll position of the content
            // below it; our content is a SwiftUI hierarchy whose detail area is
            // a WKWebView, which AppKit can't introspect, so that inference
            // drifts — the line silently disappears and the sidebar blends into
            // the titlebar. `.line` draws it unconditionally. Re-applied on
            // every update so it survives AppKit resetting window chrome.
            if pinsTitlebarSeparator, window.titlebarSeparatorStyle != .line {
                window.titlebarSeparatorStyle = .line
            }

            let raw = appTheme.rawValue
            guard window !== self.window || raw != lastThemeRaw else { return }
            self.window = window
            self.lastThemeRaw = raw
            window.appearance = appTheme.nsAppearance
        }
    }
}
