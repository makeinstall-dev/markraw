import SwiftUI

// MARK: - App Theme

enum AppTheme: String, CaseIterable, Identifiable {
    case auto = "auto"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "Auto"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Markdown Theme

enum MarkdownTheme: String, CaseIterable, Identifiable {
    case auto = "auto"
    case githubLight = "github-light"
    case githubDark = "github-dark"
    case githubDimmed = "github-dimmed"
    case solarizedLight = "solarized-light"
    case solarizedDark = "solarized-dark"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "Auto (match app)"
        case .githubLight: return "GitHub Light"
        case .githubDark: return "GitHub Dark"
        case .githubDimmed: return "GitHub Dimmed"
        case .solarizedLight: return "Solarized Light"
        case .solarizedDark: return "Solarized Dark"
        }
    }

    var isDark: Bool {
        switch self {
        case .auto: return false // resolved at runtime
        case .githubLight, .solarizedLight: return false
        case .githubDark, .githubDimmed, .solarizedDark: return true
        }
    }

    /// Resolve the "auto" theme based on the effective app appearance
    func resolved(appIsDark: Bool) -> MarkdownTheme {
        if self == .auto {
            return appIsDark ? .githubDark : .githubLight
        }
        return self
    }

    var colors: ThemeColors {
        switch self {
        case .auto:
            return MarkdownTheme.githubLight.colors
        case .githubLight:
            return ThemeColors(
                background: "#ffffff",
                foreground: "#1f2328",
                codeBg: "#f6f8fa",
                inlineCodeBg: "#eff1f3",
                hljsBg: "#f6f8fa",
                colorMode: "light"
            )
        case .githubDark:
            return ThemeColors(
                background: "#0d1117",
                foreground: "#e6edf3",
                codeBg: "#161b22",
                inlineCodeBg: "#343942",
                hljsBg: "#161b22",
                colorMode: "dark"
            )
        case .githubDimmed:
            return ThemeColors(
                background: "#22272e",
                foreground: "#adbac7",
                codeBg: "#2d333b",
                inlineCodeBg: "#3b424b",
                hljsBg: "#2d333b",
                colorMode: "dark"
            )
        case .solarizedLight:
            return ThemeColors(
                background: "#fdf6e3",
                foreground: "#657b83",
                codeBg: "#eee8d5",
                inlineCodeBg: "#eee8d5",
                hljsBg: "#eee8d5",
                colorMode: "light"
            )
        case .solarizedDark:
            return ThemeColors(
                background: "#002b36",
                foreground: "#839496",
                codeBg: "#073642",
                inlineCodeBg: "#073642",
                hljsBg: "#073642",
                colorMode: "dark"
            )
        }
    }
}

// MARK: - Theme Colors

struct ThemeColors {
    let background: String
    let foreground: String
    let codeBg: String
    let inlineCodeBg: String
    let hljsBg: String
    let colorMode: String // "light" or "dark"

    var isDark: Bool { colorMode == "dark" }
    var highlightCSS: String { isDark ? "github-highlight-dark" : "github-highlight" }
}
