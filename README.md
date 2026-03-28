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
- **Navigation history** — back/forward buttons in the toolbar to revisit previously viewed files
- **In-file search** — search field in the toolbar highlights matches in yellow, with the active match in orange
- **File filter** — search bar at the top of the sidebar to filter files across all open folders
- **Drag and drop** — drag `.md` files or folders onto the app window or the sidebar
- **Link handling** — external links open in your default browser; local `.md` links open in the app
- **Live sidebar updates** — sidebar auto-rescans folders when you switch back to the app
- **Subfolder file counts** — subfolders in the sidebar display the number of Markdown files they contain (recursive count)
- **Folder context menu** — right-click a folder in the sidebar to refresh or remove it; click the folder name/icon to expand or collapse
- **About screen** — **Markdown Viewer > About Markdown Viewer** shows app name, version, author, and a link to the GitHub repository
- **QuickLook extension** — press Space on any `.md` file in Finder to preview it
- **Configurable ignored folders** — skip `node_modules`, `.git`, `build`, etc. (customizable in Settings)
- **Command line tool** — install `mdv` from the app menu to open files and folders from the terminal (`mdv README.md`, `mdv docs/`)
- **Terminal support** — `open -a "Markdown Viewer" /path/to/file-or-folder` or use the `mdv` command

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
| `Cmd + R` | Refresh current file |
| `Cmd + F` | Focus "Search in file" field |
| `Cmd + Shift + F` | Focus "Filter files" field in the sidebar |
| `Cmd + [` | Navigate back |
| `Cmd + ]` | Navigate forward |
| `Cmd + ,` | Settings |
| `Space` (in Finder) | QuickLook preview |

## Command Line Tool

Markdown Viewer includes an optional `mdv` command line tool. Install it from **Markdown Viewer > Install Command Line Tool...** or from the **Command Line Tool** section in **Settings** (`Cmd + ,`). Installation requires an admin password.

```bash
# Open a file
mdv README.md

# Open a folder
mdv docs/

# Open multiple files
mdv file1.md file2.md

# Launch the app with no arguments
mdv
```

The tool is installed to `/usr/local/bin/mdv`. You can uninstall it from Settings.

The CLI validates that files exist before opening them and shows clear error messages if the app cannot be found (the app must be launched at least once so macOS can register it).

## Documentation

- **[Getting Started](GETTING_STARTED.md)** — installation, usage, troubleshooting, and building from source
- **[Contributing](CONTRIBUTING.md)** — how to contribute to the project

## Project Structure

```
MarkdownViewer/
├── MarkdownViewerApp.swift    # App entry point, AppDelegate, keyboard shortcuts, CLIInstaller, AboutWindow
├── AppState.swift             # State management, file scanning, navigation history, auto-rescan
├── MainView.swift             # All views: welcome, sidebar, file filter, tree, preview, toolbar
├── MarkdownWebView.swift      # WKWebView wrapper, in-file search, link handling
├── Preferences.swift          # Theme enums and color definitions
├── SettingsView.swift         # Settings dialog with theme cards and CLI tool management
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
