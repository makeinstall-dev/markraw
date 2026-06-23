# Markraw

A lightweight, native macOS app for previewing and editing Markdown files with GitHub-flavored styling, syntax highlighting, tabs, and dark mode support.

![Markraw Screenshot](docs/screenshots/toc_sidebar.png)

_See [more screenshots](docs/screenshots.md) — edit, split, dark mode, settings, and more._

## Features

- **GitHub-flavored Markdown** — renders tables, task lists, strikethrough, autolinks, and more
- **Syntax highlighting** — 190+ languages powered by highlight.js
- **Multiple themes** — GitHub Light, GitHub Dark, GitHub Dimmed, Solarized Light, Solarized Dark
- **App theme** — Auto (follows system), Light, or Dark — independent from the Markdown theme
- **Tabs** — open multiple files in tabs, each with its own content, scroll position, and navigation history
- **Edit mode** — preview, edit, or side-by-side split view with live preview (Cmd+E to cycle)
- **Markdown editor** — syntax-highlighted editing with monospaced font, undo support, and regex-based highlighting
- **File saving** — save edited files with Cmd+S, unsaved changes indicator, confirmation dialog on navigation
- **Command palette** — Cmd+P opens a fuzzy file search across all open folders
- **Global text search** — search file contents across all folders, results grouped by file with line previews
- **Activity bar** — vertical icon strip (Explorer, Search, Favorites) that switches the sidebar panel, like VS Code
- **Favorites** — star files via right-click (in the folder tree, the Files list, or on a tab) or `Cmd + D`; access them from the dedicated Favorites panel in the activity bar
- **Folder browsing** — open a folder and browse all `.md` files in a tree-structured sidebar
- **Multi-folder support** — open multiple folders at once, each shown as a collapsible tree
- **Sort options** — sort files by name (A-Z / Z-A) or by modification date (newest / oldest)
- **Navigation history** — per-tab back/forward buttons in the toolbar to revisit previously viewed files
- **In-file search** — search field in the toolbar highlights matches in yellow, with the active match in orange
- **File filter** — search bar at the top of the sidebar to filter files across all open folders
- **Drag and drop** — drag `.md` files or folders onto the app window or the sidebar
- **Link handling** — external links open in your default browser; local `.md` links open in the app
- **Live sidebar updates** — sidebar auto-rescans folders when you switch back to the app
- **Subfolder file counts** — subfolders in the sidebar display the number of Markdown files they contain (recursive count)
- **Folder context menu** — right-click a folder in the sidebar to refresh or remove it; click the folder name/icon to expand or collapse
- **About screen** — **Markraw > About Markraw** shows app name, version, author, and a link to the GitHub repository
- **QuickLook extension** — press Space on any `.md` file in Finder to preview it
- **Configurable ignored folders** — skip `node_modules`, `.git`, `build`, etc. (customizable in Settings)
- **Command line tool** — install `markraw` from the app menu to open files and folders from the terminal (`markraw README.md`, `markraw docs/`)
- **Terminal support** — `open -a "Markraw" /path/to/file-or-folder` or use the `markraw` command

## Requirements

- macOS 13.0 (Ventura) or later
- Apple Silicon or Intel Mac (Universal build)

## Download

**[⬇ Download the latest release](https://github.com/carlosrberto/markraw-app/releases/latest)** or [browse all releases](https://github.com/carlosrberto/markraw-app/releases).

> **First launch:** Markraw isn't signed or notarized, so macOS Gatekeeper blocks the downloaded app the first time (_"Apple could not verify…"_). Open it via **System Settings → Privacy & Security → Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/Markraw.app`. Details in [Troubleshooting](docs/USER_GUIDE.md#macos-blocks-the-app).

See the [User Guide](docs/USER_GUIDE.md) for installation instructions and troubleshooting.

## Keyboard Shortcuts

Markraw uses familiar macOS shortcuts (`Cmd + O` open, `Cmd + P` go to file, `Cmd + E` toggle edit mode, `Cmd + S` save, `Cmd + D` toggle favorite, plus `Cmd + F` / `Cmd + Shift + F` / `Cmd + Option + F` for the three search fields, and more). See the full table in [Keyboard Shortcuts](docs/USER_GUIDE.md#keyboard-shortcuts).

## Command Line Tool

Markraw includes an optional `markraw` command line tool (`markraw README.md`, `markraw docs/`) — install it from **Markraw > Install Command Line Tool...**. See [Command Line Tool](docs/USER_GUIDE.md#command-line-tool-markraw) for installation, usage, and uninstall.

## Documentation

- **[User Guide](docs/USER_GUIDE.md)** — installation, usage, troubleshooting, and building from source
- **[Contributing](CONTRIBUTING.md)** — how to contribute to the project

## Project Structure

```
Markraw/
├── MarkrawApp.swift           # App entry point + AppDelegate, menu commands/keyboard shortcuts
├── AppState.swift             # Coordinator: owns the stores/services, holds cross-cutting UI state
├── MainView.swift             # Always renders BrowserView (welcome shows in detail area when no file is open), Quick Open overlay
├── MarkdownWebView.swift      # WKWebView wrapper, in-file search, link handling
├── Preferences.swift          # Theme enums and color definitions
├── SettingsView.swift         # Settings tabs: Appearance, Content, General (ignored folders, CLI tool)
├── Stores/
│   ├── WorkspaceStore.swift       # Open folders + standalone files + folder scanning
│   └── TabStore.swift             # Tabs array, active selection, open/close/cycle
├── Services/
│   ├── DialogService.swift        # NSOpenPanel/NSSavePanel/NSAlert behind a protocol
│   ├── FileWatcherService.swift   # FSEvents folder watching
│   ├── FileSearchService.swift    # Async cross-file content search
│   └── FileScanner.swift          # Folder scanning for .md files
├── Helpers/
│   ├── FileSystemClient.swift     # File IO seam (live + in-memory fake)
│   ├── CLIInstaller.swift         # Installs/uninstalls the `markraw` CLI
│   ├── DropHandler.swift          # Drag-and-drop file handling
│   └── FuzzyMatch.swift           # Fuzzy matching for Quick Open
├── Models/
│   ├── MarkdownFileItem.swift     # MarkdownFileItem + OpenFolder value types
│   ├── TOCItem.swift              # TOC entry + heading extraction
│   ├── TabState.swift             # Per-tab state (content, history, TOC)
│   ├── SettingsStore.swift        # Typed UserDefaults-backed settings
│   ├── FavoritesStore.swift       # Favorite file persistence
│   ├── FileTreeNode.swift         # Tree data model for sidebar
│   ├── SidebarPanel.swift         # Activity bar panel enum
│   ├── SortOrder.swift            # File sort options
│   ├── ViewMode.swift             # Preview/Edit/Split mode enum
│   └── SearchResult.swift         # Global search result structs
├── Views/
│   ├── BrowserView.swift          # Activity bar + sidebar + tab bar + detail area layout
│   ├── SidebarView.swift          # File filter, sort menu, Files section + folder trees
│   ├── TabBarView.swift           # Tab bar with close buttons and context menu
│   ├── ActivityBarView.swift      # Vertical icon strip (Explorer, Search, Favorites)
│   ├── QuickOpenView.swift        # Cmd+P fuzzy file search overlay (Quick Open)
│   ├── GlobalSearchView.swift     # Cross-file text search with line previews
│   ├── FavoritesPanelView.swift   # Favorites sidebar panel
│   ├── MarkdownEditorView.swift   # Markdown editor (NSTextView) with syntax highlighting
│   ├── MarkdownPreviewView.swift  # Preview wrapper with TOC scroll binding
│   ├── FolderTreeView.swift       # Folder/subfolder tree with context menus
│   ├── WelcomeView.swift          # Welcome screen with Open File/Folder cards
│   ├── TOCView.swift              # Table of contents (right sidebar)
│   ├── SearchInFileField.swift    # Toolbar search field
│   ├── HelpWindow.swift           # Keyboard shortcuts window
│   └── AboutWindow.swift          # About Markraw window
├── Info.plist                 # File type associations
├── Assets.xcassets/           # App icon
└── Resources/                 # github-markdown.css, github-highlight[-dark].css, highlight.min.js, marked.min.js

MarkrawTests/                  # 158 unit tests (pure logic + stores/seams + AppState behavior)

QuickLookExtension/
├── PreviewViewController.swift  # QuickLook preview rendering
├── Info.plist
└── QuickLookExtension.entitlements

scripts/
├── generate-icon.swift        # Icon generator script
└── changelog.sh               # Groups commits by conventional type for the changelog
```

## Tech Stack

- **SwiftUI** — app UI and layout
- **WKWebView** — Markdown rendering via HTML/CSS/JS
- **NSTextView** — Markdown editing with syntax highlighting
- **marked.js** — GitHub-flavored Markdown to HTML conversion
- **highlight.js** — syntax highlighting for code blocks
- **xcodegen** — Xcode project generation from `project.yml`
- **XCTest** — 158 unit tests

## License

Markraw is free software licensed under the [GNU General Public License v3.0](LICENSE).

Copyright (C) 2026 Carlos Roberto Gomes Junior

You may use, study, share, and modify it under the terms of the GPLv3. If you distribute a modified version, you must also release it under the GPLv3 with the corresponding source code. Markraw comes with no warranty, to the extent permitted by law. See [LICENSE](LICENSE) for the full text.

Bundled third-party components — [marked](https://github.com/markedjs/marked) and [highlight.js](https://github.com/highlightjs/highlight.js) — are MIT licensed and remain under their own terms.
