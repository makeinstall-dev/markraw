# Markdown Viewer

A lightweight, native macOS app for previewing Markdown files with GitHub-flavored styling, syntax highlighting, and dark mode support.

<!-- TODO: Add screenshot of the app here -->
<!-- ![Markdown Viewer Screenshot](docs/screenshot.png) -->

## Features

- **GitHub-flavored Markdown** — renders tables, task lists, strikethrough, autolinks, and more
- **Syntax highlighting** — 190+ languages powered by highlight.js
- **Multiple themes** — GitHub Light, GitHub Dark, GitHub Dimmed, Solarized Light, Solarized Dark
- **App theme** — Auto (follows system), Light, or Dark — independent from the Markdown theme
- **Folder browsing** — open a folder and browse all `.md` files in a tree-structured sidebar
- **Multi-folder support** — open multiple folders at once, each shown as a collapsible tree
- **Search** — filter files across all open folders
- **Drag and drop** — drag `.md` files or folders onto the app window
- **QuickLook extension** — press Space on any `.md` file in Finder to preview it
- **Configurable ignored folders** — skip `node_modules`, `.git`, `build`, etc. (customizable in Settings)
- **Terminal support** — `open -a "Markdown Viewer" /path/to/file-or-folder`

## Requirements

- macOS 13.0 (Ventura) or later
- Apple Silicon or Intel Mac (Universal build)

## Download

<!-- TODO: Replace with actual GitHub Releases URL -->
Download the latest release from [GitHub Releases](https://github.com/your-username/markdown-viewer/releases).

See the [Getting Started Guide](GETTING_STARTED.md) for installation instructions and troubleshooting.

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `Cmd + O` | Open file |
| `Cmd + Shift + O` | Open folder |
| `Cmd + ,` | Settings |
| `Space` (in Finder) | QuickLook preview |

## Documentation

- **[Getting Started](GETTING_STARTED.md)** — installation, usage, troubleshooting, and building from source
- **[Contributing](CONTRIBUTING.md)** — how to contribute to the project

## Project Structure

```
MarkdownViewer/
├── MarkdownViewerApp.swift    # App entry point, AppDelegate
├── AppState.swift             # State management, file scanning
├── MainView.swift             # All views: welcome, sidebar, tree, preview
├── MarkdownWebView.swift      # WKWebView wrapper for rendering
├── Preferences.swift          # Theme enums and color definitions
├── SettingsView.swift         # Settings dialog with theme cards
├── Info.plist                 # File type associations
├── Assets.xcassets/           # App icon
└── Resources/
    ├── github-markdown.css    # GitHub Markdown styling
    ├── github-highlight.css   # Syntax highlighting (light)
    ├── github-highlight-dark.css
    ├── highlight.min.js       # highlight.js library
    └── marked.min.js          # Markdown parser library

QuickLookExtension/
├── PreviewViewController.swift  # QuickLook preview rendering
├── Info.plist
└── QuickLookExtension.entitlements

scripts/
└── generate-icon.swift        # Icon generator script
```

## Tech Stack

- **SwiftUI** — app UI and layout
- **WKWebView** — Markdown rendering via HTML/CSS/JS
- **marked.js** — GitHub-flavored Markdown to HTML conversion
- **highlight.js** — syntax highlighting for code blocks
- **xcodegen** — Xcode project generation from `project.yml`

## TODO

- [ ] Add screenshots to README
- [ ] Replace placeholder GitHub URLs with actual repo links
- [ ] Replace placeholder download URL with GitHub Releases link
- [ ] Add a LICENSE file
- [ ] Create a Universal build (ARM + Intel) for distribution
- [ ] Set up GitHub Actions for automated builds
- [ ] Add Homebrew cask formula
- [ ] Publish to GitHub Releases with pre-built `.app` zip

## License

<!-- TODO: Choose and add a license -->
This project is not yet licensed. A license will be added before public release.
