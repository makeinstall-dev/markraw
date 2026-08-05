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
    case oneLight = "one-light"
    case monokai = "monokai"
    case catppuccinLatte = "catppuccin-latte"
    case catppuccinFrappe = "catppuccin-frappe"
    case catppuccinMacchiato = "catppuccin-macchiato"
    case catppuccinMocha = "catppuccin-mocha"
    case tokyoNight = "tokyo-night"
    case rosePine = "rose-pine"
    case gruvboxDark = "gruvbox-dark"
    case gruvboxLight = "gruvbox-light"
    case everforestDark = "everforest-dark"
    case everforestLight = "everforest-light"
    case kanagawa = "kanagawa"
    case ayuMirage = "ayu-mirage"
    case ayuLight = "ayu-light"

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
        case .oneLight: return "One Light"
        case .monokai: return "Monokai"
        case .catppuccinLatte: return "Catppuccin Latte"
        case .catppuccinFrappe: return "Catppuccin Frappé"
        case .catppuccinMacchiato: return "Catppuccin Macchiato"
        case .catppuccinMocha: return "Catppuccin Mocha"
        case .tokyoNight: return "Tokyo Night"
        case .rosePine: return "Rosé Pine"
        case .gruvboxDark: return "Gruvbox Dark"
        case .gruvboxLight: return "Gruvbox Light"
        case .everforestDark: return "Everforest Dark"
        case .everforestLight: return "Everforest Light"
        case .kanagawa: return "Kanagawa"
        case .ayuMirage: return "Ayu Mirage"
        case .ayuLight: return "Ayu Light"
        }
    }

    var isDark: Bool {
        switch self {
        case .auto, .githubLight, .solarizedLight, .catppuccinLatte,
             .oneLight, .gruvboxLight, .everforestLight, .ayuLight: return false
        default: return true
        }
    }

    func resolved(appIsDark: Bool) -> MarkdownTheme {
        if self == .auto {
            // Dark mode uses GitHub Dimmed (#22272e) rather than GitHub Dark
            // (#0d1117): its medium-gray background sits closer to the native
            // macOS dark window chrome, so the rendered content doesn't read as
            // a near-black panel against a lighter app window.
            return appIsDark ? .githubDimmed : .githubLight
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

        case .oneLight:
            return ThemeColors(
                background: "#fafafa", foreground: "#383a42",
                codeBg: "#f0f0f0", inlineCodeBg: "#e5e5e6", hljsBg: "#f0f0f0",
                colorMode: "light",
                syntax: .init(base: "#383a42", comment: "#a0a1a7", keyword: "#a626a4",
                              string: "#50a14f", number: "#986801", function: "#4078f2",
                              tag: "#e45649", link: "#4078f2")
            )

        case .catppuccinFrappe:
            return ThemeColors(
                background: "#303446", foreground: "#c6d0f5",
                codeBg: "#414559", inlineCodeBg: "#51576d", hljsBg: "#414559",
                colorMode: "dark",
                syntax: .init(base: "#c6d0f5", comment: "#737994", keyword: "#ca9ee6",
                              string: "#a6d189", number: "#ef9f76", function: "#8caaee",
                              tag: "#e78284", link: "#8caaee")
            )

        case .catppuccinMacchiato:
            return ThemeColors(
                background: "#24273a", foreground: "#cad3f5",
                codeBg: "#363a4f", inlineCodeBg: "#494d64", hljsBg: "#363a4f",
                colorMode: "dark",
                syntax: .init(base: "#cad3f5", comment: "#6e738d", keyword: "#c6a0f6",
                              string: "#a6da95", number: "#f5a97f", function: "#8aadf4",
                              tag: "#ed8796", link: "#8aadf4")
            )

        case .gruvboxDark:
            return ThemeColors(
                background: "#282828", foreground: "#ebdbb2",
                codeBg: "#3c3836", inlineCodeBg: "#504945", hljsBg: "#3c3836",
                colorMode: "dark",
                syntax: .init(base: "#ebdbb2", comment: "#928374", keyword: "#fb4934",
                              string: "#b8bb26", number: "#d3869b", function: "#8ec07c",
                              tag: "#fabd2f", link: "#83a598")
            )

        case .gruvboxLight:
            return ThemeColors(
                background: "#fbf1c7", foreground: "#3c3836",
                codeBg: "#ebdbb2", inlineCodeBg: "#d5c4a1", hljsBg: "#ebdbb2",
                colorMode: "light",
                syntax: .init(base: "#3c3836", comment: "#7c6f64", keyword: "#9d0006",
                              string: "#79740e", number: "#8f3f71", function: "#427b58",
                              tag: "#b57614", link: "#076678")
            )

        case .everforestDark:
            return ThemeColors(
                background: "#2d353b", foreground: "#d3c6aa",
                codeBg: "#343f44", inlineCodeBg: "#3d484d", hljsBg: "#343f44",
                colorMode: "dark",
                syntax: .init(base: "#d3c6aa", comment: "#859289", keyword: "#e67e80",
                              string: "#a7c080", number: "#d699b6", function: "#83c092",
                              tag: "#dbbc7f", link: "#7fbbb3")
            )

        case .everforestLight:
            return ThemeColors(
                background: "#fdf6e3", foreground: "#5c6a72",
                codeBg: "#f4f0d9", inlineCodeBg: "#efebd4", hljsBg: "#f4f0d9",
                colorMode: "light",
                syntax: .init(base: "#5c6a72", comment: "#939f91", keyword: "#f85552",
                              string: "#8da101", number: "#df69ba", function: "#35a77c",
                              tag: "#dfa000", link: "#3a94c5")
            )

        case .kanagawa:
            return ThemeColors(
                background: "#1f1f28", foreground: "#dcd7ba",
                codeBg: "#2a2a37", inlineCodeBg: "#363646", hljsBg: "#2a2a37",
                colorMode: "dark",
                syntax: .init(base: "#dcd7ba", comment: "#727169", keyword: "#957fb8",
                              string: "#98bb6c", number: "#d27e99", function: "#7e9cd8",
                              tag: "#e46876", link: "#7fb4ca")
            )

        case .ayuMirage:
            return ThemeColors(
                background: "#1f2430", foreground: "#cccac2",
                codeBg: "#232834", inlineCodeBg: "#2d3640", hljsBg: "#232834",
                colorMode: "dark",
                syntax: .init(base: "#cccac2", comment: "#5c6773", keyword: "#ffa759",
                              string: "#d5ff80", number: "#dfbfff", function: "#ffd173",
                              tag: "#5ccfe6", link: "#73d0ff")
            )

        case .ayuLight:
            return ThemeColors(
                background: "#fafafa", foreground: "#5c6166",
                codeBg: "#f3f4f5", inlineCodeBg: "#eaedf0", hljsBg: "#f3f4f5",
                colorMode: "light",
                syntax: .init(base: "#5c6166", comment: "#787b80", keyword: "#fa8d3e",
                              string: "#86b300", number: "#a37acc", function: "#f2ae49",
                              tag: "#55b4d4", link: "#399ee6")
            )
        }
    }
}

// MARK: - Export Theme

/// Theme used when exporting a document (to PDF or HTML). Independent from the
/// on-screen markdown theme: `.matchSelected` follows whatever markdown theme is
/// active, while `.fixed` always exports with a specific theme regardless of the
/// preview. (Auto is intentionally excluded from the fixed options because
/// `.matchSelected` already covers the "follow the app" case.)
enum ExportTheme: RawRepresentable, Identifiable, Hashable, CaseIterable {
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
    static var allCases: [ExportTheme] {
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

    /// The page background as an `NSColor` — fed to the web view's
    /// `underPageBackgroundColor` so the pre-render paint and rubber-band
    /// overscroll match the theme instead of flashing the system default.
    var nsBackground: NSColor { NSColor(hex: background) ?? .textBackgroundColor }
}
