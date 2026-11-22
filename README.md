# Markraw

A lightweight, native macOS app for previewing and editing Markdown files with GitHub-flavored styling, syntax highlighting, tabs, and dark mode support.

![Markraw Screenshot](docs/screenshots/toc-light.png)

_See [more screenshots](docs/screenshots.md) — edit, split, dark mode, settings, and more._

**Website:** [markraw.app](https://markraw.app) has the user guide, a gallery of what Markraw renders, and the download.

## Features

- **GitHub-flavored Markdown** — tables, task lists, strikethrough, autolinks, and syntax-highlighted code (190+ languages via highlight.js)
- **Diagrams & math** — Mermaid diagrams (` ```mermaid `) and LaTeX math (`$…$`, `$$…$$`, ` ```math `) render like on GitHub, in the preview, exports, and QuickLook — fully offline
- **GitHub alerts** — `> [!NOTE]`, `[!TIP]`, `[!IMPORTANT]`, `[!WARNING]`, and `[!CAUTION]` blockquotes render as GitHub's colored callouts, in the preview, exports, and QuickLook
- **20+ built-in themes** — GitHub (Light/Dark/Dimmed), Solarized, Dracula, Nord, Catppuccin, Tokyo Night, Gruvbox, and more, with a macOS dark-mode match; the app theme is independent from the Markdown theme
- **Tabs & multiple windows** — open many files in tabs and several independent workspace windows at once, each with its own content, scroll position, and navigation history — and reopened, with their folders and tabs, the next time you launch the app
- **Edit modes** — preview, edit, or side-by-side split with live preview and inline syntax highlighting (Cmd+E to cycle)
- **Folder browsing** — open one or more folders and browse `.md` files in a tree-structured sidebar with per-subfolder counts, sort options, reorderable folders, and right-click rename/delete on files and folders
- **Fast navigation** — Quick Open fuzzy file search (Cmd+P), global content search across all folders, and in-file search
- **Favorites & activity bar** — star files (Cmd+D) and switch between Explorer, Search, and Favorites panels, VS Code-style
- **Live auto-refresh** — the sidebar and open files update the moment they change on disk, with smart handling when a file changes both on disk and in your unsaved edits
- **Export** — export to a PDF with A4 or US Letter pages, page breaks where you want them and optional page numbers, or to a self-contained HTML file with images embedded
- **QuickLook preview** — press Space on any `.md` file in Finder to see it rendered
- **Command line tool** — install `markraw` to open files and folders from the terminal (`markraw README.md`, `markraw docs/`)
- **Localized in 15 languages** — follows your macOS system language, or pick one in Settings

_See the [User Guide](docs/USER_GUIDE.md) for the full feature tour._

## Requirements

- macOS 13.3 (Ventura) or later
- Apple Silicon or Intel Mac (Universal build)

## Download

**[⬇ Download the latest release](https://github.com/carlosrberto/markraw/releases/latest)** or [browse all releases](https://github.com/carlosrberto/markraw/releases).

> **First launch:** Markraw isn't signed or notarized, so macOS Gatekeeper blocks the downloaded app the first time (_"Apple could not verify…"_). Open it via **System Settings → Privacy & Security → Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/Markraw.app`. Details in [Troubleshooting](docs/guide/troubleshooting.md#macos-blocks-the-app).

See [Installation](docs/guide/installation.md) and [Troubleshooting](docs/guide/troubleshooting.md) in the User Guide.

## Documentation

- **[User Guide](docs/USER_GUIDE.md)** — installation, full feature tour, keyboard shortcuts, troubleshooting, and building from source
- **[Contributing](CONTRIBUTING.md)** — architecture overview and how to contribute
- **[Changelog](CHANGELOG.md)** — release history
- **[Screenshots](docs/screenshots.md)** — preview, edit, split, dark mode, and settings
- **[Sample documents](samples/README.md)** — one file per kind of content Markraw can render (text, images, tables, code, diagrams, math, alerts, front matter); open the folder in Markraw (`markraw samples/`) to try every feature

## Keyboard Shortcuts

Markraw uses familiar macOS shortcuts (`Cmd + O` open, `Cmd + P` go to file, `Cmd + E` toggle edit mode, `Cmd + S` save, `Cmd + D` toggle favorite, plus `Cmd + F` / `Cmd + Shift + F` / `Cmd + Option + F` for the three search fields, and more). See the full table in [Keyboard Shortcuts](docs/guide/keyboard-shortcuts.md).

## Command Line Tool

Markraw includes an optional `markraw` command line tool (`markraw README.md`, `markraw docs/`) — install it from **Markraw > Install Command Line Tool...**. See [Command Line Tool](docs/guide/command-line.md#command-line-tool-markraw) for installation, usage, and uninstall.

## Tech Stack

- **SwiftUI** — app UI and layout
- **WKWebView** — Markdown rendering via HTML/CSS/JS
- **NSTextView** — Markdown editing with syntax highlighting
- **marked.js** — GitHub-flavored Markdown to HTML conversion
- **highlight.js** — syntax highlighting for code blocks
- **Mermaid** and **KaTeX** — diagrams and math, bundled and loaded only by documents that use them
- **xcodegen** — Xcode project generation from `project.yml`
- **XCTest** — 370+ unit tests

The codebase architecture is documented in [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Markraw is free software licensed under the [GNU General Public License v3.0](LICENSE).

Copyright (C) 2026 Carlos Roberto Gomes Junior

You may use, study, share, and modify it under the terms of the GPLv3. If you distribute a modified version, you must also release it under the GPLv3 with the corresponding source code. Markraw comes with no warranty, to the extent permitted by law. See [LICENSE](LICENSE) for the full text.

Bundled third-party components — [marked](https://github.com/markedjs/marked), [highlight.js](https://github.com/highlightjs/highlight.js), [Mermaid](https://github.com/mermaid-js/mermaid), [KaTeX](https://github.com/KaTeX/KaTeX), and the alert icons from [Octicons](https://github.com/primer/octicons) — are MIT licensed and remain under their own terms.
