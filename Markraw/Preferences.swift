// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - App Theme

enum AppTheme: String, CaseIterable, Identifiable {
    case auto = "auto"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return String(localized: "Auto", comment: "App theme option: follow the system appearance")
        case .light: return String(localized: "Light", comment: "App theme option: light appearance")
        case .dark: return String(localized: "Dark", comment: "App theme option: dark appearance")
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
    case dracula = "dracula"
    case nord = "nord"
    case oneDark = "one-dark"
    case monokai = "monokai"
    case catppuccinLatte = "catppuccin-latte"
    case catppuccinMocha = "catppuccin-mocha"
    case tokyoNight = "tokyo-night"
    case rosePine = "rose-pine"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return String(localized: "Auto (match app)", comment: "Markdown theme option: follow the app theme. Other theme names below are brand names and are not translated.")
        case .githubLight: return "GitHub Light"
        case .githubDark: return "GitHub Dark"
        case .githubDimmed: return "GitHub Dimmed"
        case .solarizedLight: return "Solarized Light"
        case .solarizedDark: return "Solarized Dark"
        case .dracula: return "Dracula"
        case .nord: return "Nord"
        case .oneDark: return "One Dark"
        case .monokai: return "Monokai"
        case .catppuccinLatte: return "Catppuccin Latte"
        case .catppuccinMocha: return "Catppuccin Mocha"
        case .tokyoNight: return "Tokyo Night"
        case .rosePine: return "Rosé Pine"
        }
    }

    var isDark: Bool {
        switch self {
        case .auto, .githubLight, .solarizedLight, .catppuccinLatte: return false
        default: return true
        }
    }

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
                background: "#ffffff", foreground: "#1f2328",
                codeBg: "#f6f8fa", inlineCodeBg: "#eff1f3", hljsBg: "#f6f8fa",
                colorMode: "light",
                syntax: .init(base: "#24292e", comment: "#57606a", keyword: "#cf222e",
                              string: "#0a3069", number: "#0550ae", function: "#8250df",
                              tag: "#116329", link: "#0969da")
            )

        case .githubDark:
            return ThemeColors(
                background: "#0d1117", foreground: "#e6edf3",
                codeBg: "#161b22", inlineCodeBg: "#343942", hljsBg: "#161b22",
                colorMode: "dark",
                syntax: .init(base: "#e6edf3", comment: "#8b949e", keyword: "#ff7b72",
                              string: "#a5d6ff", number: "#79c0ff", function: "#d2a8ff",
                              tag: "#7ee787", link: "#58a6ff")
            )

        case .githubDimmed:
            return ThemeColors(
                background: "#22272e", foreground: "#adbac7",
                codeBg: "#2d333b", inlineCodeBg: "#3b424b", hljsBg: "#2d333b",
                colorMode: "dark",
                syntax: .init(base: "#adbac7", comment: "#768390", keyword: "#f47067",
                              string: "#96d0ff", number: "#6cb6ff", function: "#dcbdfb",
                              tag: "#8ddb8c", link: "#539bf5")
            )

        case .solarizedLight:
            return ThemeColors(
                background: "#fdf6e3", foreground: "#657b83",
                codeBg: "#eee8d5", inlineCodeBg: "#eee8d5", hljsBg: "#eee8d5",
                colorMode: "light",
                syntax: .init(base: "#657b83", comment: "#93a1a1", keyword: "#859900",
                              string: "#2aa198", number: "#d33682", function: "#268bd2",
                              tag: "#b58900", link: "#268bd2")
            )

        case .solarizedDark:
            return ThemeColors(
                background: "#002b36", foreground: "#839496",
                codeBg: "#073642", inlineCodeBg: "#073642", hljsBg: "#073642",
                colorMode: "dark",
                syntax: .init(base: "#839496", comment: "#586e75", keyword: "#859900",
                              string: "#2aa198", number: "#d33682", function: "#268bd2",
                              tag: "#b58900", link: "#268bd2")
            )

        case .dracula:
            return ThemeColors(
                background: "#282a36", foreground: "#f8f8f2",
                codeBg: "#343746", inlineCodeBg: "#3c3f58", hljsBg: "#343746",
                colorMode: "dark",
                syntax: .init(base: "#f8f8f2", comment: "#6272a4", keyword: "#ff79c6",
                              string: "#f1fa8c", number: "#bd93f9", function: "#50fa7b",
                              tag: "#ff79c6", link: "#8be9fd")
            )

        case .nord:
            return ThemeColors(
                background: "#2e3440", foreground: "#d8dee9",
                codeBg: "#3b4252", inlineCodeBg: "#434c5e", hljsBg: "#3b4252",
                colorMode: "dark",
                syntax: .init(base: "#d8dee9", comment: "#616e88", keyword: "#81a1c1",
                              string: "#a3be8c", number: "#b48ead", function: "#88c0d0",
                              tag: "#81a1c1", link: "#88c0d0")
            )

        case .oneDark:
            return ThemeColors(
                background: "#282c34", foreground: "#abb2bf",
                codeBg: "#2c313a", inlineCodeBg: "#3a3f4b", hljsBg: "#2c313a",
                colorMode: "dark",
                syntax: .init(base: "#abb2bf", comment: "#5c6370", keyword: "#c678dd",
                              string: "#98c379", number: "#d19a66", function: "#61afef",
                              tag: "#e06c75", link: "#61afef")
            )

        case .monokai:
            return ThemeColors(
                background: "#272822", foreground: "#f8f8f2",
                codeBg: "#2e2f2a", inlineCodeBg: "#3e3d32", hljsBg: "#2e2f2a",
                colorMode: "dark",
                syntax: .init(base: "#f8f8f2", comment: "#75715e", keyword: "#f92672",
                              string: "#e6db74", number: "#ae81ff", function: "#a6e22e",
                              tag: "#f92672", link: "#66d9ef")
            )

        case .catppuccinLatte:
            return ThemeColors(
                background: "#eff1f5", foreground: "#4c4f69",
                codeBg: "#e6e9ef", inlineCodeBg: "#dce0e8", hljsBg: "#e6e9ef",
                colorMode: "light",
                syntax: .init(base: "#4c4f69", comment: "#9ca0b0", keyword: "#8839ef",
                              string: "#40a02b", number: "#fe640b", function: "#1e66f5",
                              tag: "#d20f39", link: "#1e66f5")
            )

        case .catppuccinMocha:
            return ThemeColors(
                background: "#1e1e2e", foreground: "#cdd6f4",
                codeBg: "#313244", inlineCodeBg: "#45475a", hljsBg: "#313244",
                colorMode: "dark",
                syntax: .init(base: "#cdd6f4", comment: "#6c7086", keyword: "#cba6f7",
                              string: "#a6e3a1", number: "#fab387", function: "#89b4fa",
                              tag: "#f38ba8", link: "#89b4fa")
            )

        case .tokyoNight:
            return ThemeColors(
                background: "#1a1b26", foreground: "#a9b1d6",
                codeBg: "#24283b", inlineCodeBg: "#343b58", hljsBg: "#24283b",
                colorMode: "dark",
                syntax: .init(base: "#a9b1d6", comment: "#565f89", keyword: "#bb9af7",
                              string: "#9ece6a", number: "#ff9e64", function: "#7aa2f7",
                              tag: "#f7768e", link: "#7aa2f7")
            )

        case .rosePine:
            return ThemeColors(
                background: "#191724", foreground: "#e0def4",
                codeBg: "#1f1d2e", inlineCodeBg: "#26233a", hljsBg: "#1f1d2e",
                colorMode: "dark",
                syntax: .init(base: "#e0def4", comment: "#6e6a86", keyword: "#c4a7e7",
                              string: "#f6c177", number: "#ebbcba", function: "#9ccfd8",
                              tag: "#eb6f92", link: "#9ccfd8")
            )
        }
    }
}

// MARK: - PDF Export Theme

/// Theme used when exporting a document to PDF. Independent from the on-screen
/// markdown theme: `.matchSelected` follows whatever markdown theme is active,
/// while `.fixed` always exports with a specific theme regardless of the
/// preview. (Auto is intentionally excluded from the fixed options because
/// `.matchSelected` already covers the "follow the app" case.)
enum PDFExportTheme: RawRepresentable, Identifiable, Hashable, CaseIterable {
    case matchSelected
    case fixed(MarkdownTheme)

    static let matchSelectedRawValue = "match-selected"

    init?(rawValue: String) {
        if rawValue == Self.matchSelectedRawValue { self = .matchSelected; return }
        guard let theme = MarkdownTheme(rawValue: rawValue), theme != .auto else { return nil }
        self = .fixed(theme)
    }

    var rawValue: String {
        switch self {
        case .matchSelected: return Self.matchSelectedRawValue
        case .fixed(let theme): return theme.rawValue
        }
    }

    var id: String { rawValue }

    /// "Match selected theme" first, then every concrete markdown theme.
    static var allCases: [PDFExportTheme] {
        [.matchSelected] + MarkdownTheme.allCases.filter { $0 != .auto }.map { .fixed($0) }
    }

    var label: String {
        switch self {
        case .matchSelected:
            return String(localized: "Match selected theme", comment: "PDF export theme option: use whatever Markdown theme is currently active")
        case .fixed(let theme):
            return theme.label
        }
    }

    /// Resolve to concrete colors. `appIsDark` only matters for `.matchSelected`
    /// when the active markdown theme is itself Auto.
    func resolvedColors(markdownTheme: MarkdownTheme, appIsDark: Bool) -> ThemeColors {
        switch self {
        case .matchSelected:
            return markdownTheme.resolved(appIsDark: appIsDark).colors
        case .fixed(let theme):
            return theme.resolved(appIsDark: appIsDark).colors
        }
    }
}

// MARK: - Syntax Colors

struct SyntaxColors {
    let base: String
    let comment: String
    let keyword: String
    let string: String
    let number: String
    let function: String
    let tag: String
    let link: String
}

// MARK: - Theme Colors

struct ThemeColors {
    let background: String
    let foreground: String
    let codeBg: String
    let inlineCodeBg: String
    let hljsBg: String
    let colorMode: String
    let syntax: SyntaxColors

    var isDark: Bool { colorMode == "dark" }
    var highlightCSS: String { isDark ? "github-highlight-dark" : "github-highlight" }
}
