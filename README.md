# Markdown Viewer

A lightweight, native macOS app for previewing and editing Markdown files with GitHub-flavored styling, syntax highlighting, tabs, and dark mode support.

![Markdown Viewer Screenshot](docs/screenshot.png)

## Features

- **GitHub-flavored Markdown** — renders tables, task lists, strikethrough, autolinks, and more
- **Syntax highlighting** — 190+ languages powered by highlight.js
- **Multiple themes** — GitHub Light, GitHub Dark, GitHub Dimmed, Solarized Light, Solarized Dark
- **App theme** — Auto (follows system), Light, or Dark — independent from the Markdown theme
- **Tabs** — open multiple files in tabs, each with its own content, scroll position, and navigation history
- **Session persistence** — tabs are remembered between app launches
- **Edit mode** — preview, edit, or side-by-side split view with live preview (Cmd+E to cycle)
- **Markdown editor** — syntax-highlighted editing with monospaced font, undo support, and regex-based highlighting
- **File saving** — save edited files with Cmd+S, unsaved changes indicator, confirmation dialog on navigation
- **Command palette** — Cmd+P opens a fuzzy file search across all open folders
- **Global text search** — search file contents across all folders, results grouped by file with line previews
- **Activity bar** — vertical icon strip (Explorer, Search, Favorites) that switches the sidebar panel, like VS Code
- **Favorites** — star files via right-click context menu, access them from the Favorites sidebar panel
- **Folder browsing** — open a folder and browse all `.md` files in a tree-structured sidebar
- **Multi-folder support** — open multiple folders at once, each shown as a collapsible tree
- **Sort options** — sort files by name (A-Z / Z-A) or by modification date (newest / oldest)
- **Recents** — sidebar section showing the last 10 viewed files
- **Navigation history** — per-tab back/forward buttons in the toolbar to revisit previously viewed files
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

Download the latest release from [GitHub Releases](https://github.com/carlosrberto/markdown-viewer/releases).

See the [Getting Started Guide](GETTING_STARTED.md) for installation instructions and troubleshooting.

## Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `Cmd + O` | Open file |
| `Cmd + Shift + O` | Open folder |
| `Cmd + W` | Close tab |
| `Ctrl + Tab` | Next tab |
| `Ctrl + Shift + Tab` | Previous tab |
| `Cmd + P` | Go to file (command palette) |
| `Cmd + E` | Toggle edit mode (preview → edit → split) |
| `Cmd + S` | Save file |
| `Cmd + R` | Refresh current file |
| `Cmd + F` | Focus "Search in file" field |
| `Cmd + Shift + F` | Focus "Filter files" field in the sidebar |
| `Cmd + [` | Navigate back |
| `Cmd + ]` | Navigate forward |
| `Cmd + ,` | Settings |
| `Cmd + Shift + Return` | Toggle full screen |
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
├── MarkdownViewerApp.swift    # App entry point, AppDelegate, keyboard shortcuts, CLIInstaller, AboutWindow, HelpWindow
├── AppState.swift             # Tab management, file selection, navigation, edit/save, folder scanning
├── MainView.swift             # Top-level router (WelcomeView vs BrowserView), command palette overlay
├── MarkdownWebView.swift      # WKWebView wrapper, in-file search, link handling
├── Preferences.swift          # Theme enums and color definitions
├── SettingsView.swift         # Settings tabs: Appearance, Content, General (ignored folders, CLI tool)
├── Views/
│   ├── BrowserView.swift          # Activity bar + sidebar + tab bar + detail area layout
│   ├── SidebarView.swift          # File filter, sort menu, Favorites/Recents/Files sections
│   ├── TabBarView.swift           # Tab bar with close buttons and context menu
│   ├── ActivityBarView.swift      # Vertical icon strip (Explorer, Search, Favorites)
│   ├── CommandPaletteView.swift   # Cmd+P fuzzy file search overlay
│   ├── GlobalSearchView.swift     # Cross-file text search with line previews
│   ├── FavoritesPanelView.swift   # Favorites sidebar panel
│   ├── MarkdownEditorView.swift   # Markdown editor (NSTextView) with syntax highlighting
│   ├── MarkdownPreviewView.swift  # Preview wrapper with TOC scroll binding
│   ├── FolderTreeView.swift       # Folder/subfolder tree with context menus
│   ├── WelcomeView.swift          # Welcome screen with Open File/Folder cards
│   ├── TOCView.swift              # Table of contents (right sidebar)
│   └── SearchInFileField.swift    # Toolbar search field
├── Models/
│   ├── TabState.swift             # Per-tab state (content, history, TOC)
│   ├── FavoritesStore.swift       # Favorite file persistence
│   ├── SessionStore.swift         # Tab session save/restore
│   ├── FileTreeNode.swift         # Tree data model for sidebar
│   ├── SidebarPanel.swift         # Activity bar panel enum
│   ├── SortOrder.swift            # File sort options
│   ├── ViewMode.swift             # Preview/Edit/Split mode enum
│   └── SearchResult.swift         # Global search result structs
├── Helpers/
│   ├── DropHandler.swift          # Drag-and-drop file handling
│   └── FuzzyMatch.swift           # Fuzzy matching for command palette
├── Services/
│   ├── FileSearchService.swift    # Async cross-file content search
│   ├── SyntaxHighlighter.swift    # Regex-based markdown syntax highlighting
│   └── FileScanner.swift          # Folder scanning for .md files
├── Info.plist                 # File type associations
├── Assets.xcassets/           # App icon
└── Resources/
    ├── github-markdown.css    # GitHub Markdown styling
    ├── github-highlight.css   # Syntax highlighting (light)
    ├── github-highlight-dark.css
    ├── highlight.min.js       # highlight.js library
    └── marked.min.js          # Markdown parser library

MarkdownViewerTests/
├── TOCItemTests.swift
├── FileTreeNodeTests.swift
├── AppStateTests.swift
├── SlugTests.swift
├── TabStateTests.swift
├── FavoritesStoreTests.swift
├── FuzzyMatchTests.swift
└── FileSearchServiceTests.swift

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
- **NSTextView** — Markdown editing with syntax highlighting
- **marked.js** — GitHub-flavored Markdown to HTML conversion
- **highlight.js** — syntax highlighting for code blocks
- **xcodegen** — Xcode project generation from `project.yml`
- **XCTest** — 89 unit tests

## License

All rights reserved. This source code is available for viewing but may not be copied, modified, or distributed without permission.
