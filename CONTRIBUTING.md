# Contributing to Markdown Viewer

Thanks for your interest in contributing! This guide will help you get set up and familiar with the project.

## Prerequisites

- **macOS 13.0+** (Ventura or later)
- **Xcode 15+** (install from the Mac App Store)
- **xcodegen** — install via Homebrew:
  ```bash
  brew install xcodegen
  ```

## Getting Started

1. **Clone the repo:**
   ```bash
   git clone https://github.com/your-username/markdown-viewer.git
   cd markdown-viewer
   ```

2. **Generate the Xcode project:**
   ```bash
   xcodegen generate
   ```

3. **Open in Xcode:**
   ```bash
   open MarkdownViewer.xcodeproj
   ```

4. **Build and run:** Press `Cmd + R` in Xcode. Make sure the **MarkdownViewer** scheme is selected (not QuickLookExtension).

## Project Overview

| File | Purpose |
|---|---|
| `project.yml` | Xcode project definition (used by xcodegen) |
| `MarkdownViewerApp.swift` | App entry point, `AppDelegate` for handling file/folder open events |
| `AppState.swift` | Observable state: open folders, file scanning, selection |
| `MainView.swift` | All UI views: welcome screen, sidebar, folder tree, file preview |
| `MarkdownWebView.swift` | `NSViewRepresentable` wrapping `WKWebView` for Markdown rendering |
| `Preferences.swift` | `AppTheme` and `MarkdownTheme` enums with color definitions |
| `SettingsView.swift` | Settings dialog (themes, ignored folders) |
| `QuickLookExtension/` | Finder spacebar preview extension |
| `scripts/generate-icon.swift` | Swift script to regenerate the app icon |

## How It Works

1. User opens a `.md` file or folder
2. `AppState` scans for Markdown files (respecting the excluded folders list)
3. Files are displayed in a tree-structured sidebar (`OutlineGroup` / `DisclosureGroup`)
4. When a file is selected, its content is read and passed to `MarkdownWebView`
5. `MarkdownWebView` builds an HTML page with `marked.js` (Markdown parser) + `highlight.js` (syntax highlighting) + GitHub CSS
6. The HTML is loaded into a `WKWebView` via `loadHTMLString`

## Making Changes

### Adding a new Markdown theme

1. Add a new case to the `MarkdownTheme` enum in `Preferences.swift`
2. Define its `colors` (background, foreground, code background, etc.)
3. It will automatically appear in the Settings dialog

### Modifying the sidebar

The sidebar views are in `MainView.swift`:
- `SidebarView` — top-level list with standalone files and folder trees
- `FolderTreeView` — expandable folder with `DisclosureGroup` + `OutlineGroup`
- `FileTreeNode` — tree data model built from flat file lists

### Updating bundled resources

The CSS and JS libraries are in `MarkdownViewer/Resources/`. To update:
- `marked.min.js` — download from [marked on npm](https://www.npmjs.com/package/marked)
- `highlight.min.js` — download from [highlight.js](https://highlightjs.org/)
- `github-markdown.css` — download from [github-markdown-css](https://github.com/sindresorhus/github-markdown-css)

### Regenerating the app icon

```bash
cd /path/to/markdown-viewer
swift scripts/generate-icon.swift
iconutil -c icns AppIcon.iconset -o MarkdownViewer/Resources/AppIcon.icns
rm -rf AppIcon.iconset
```

Then update the PNGs in `MarkdownViewer/Assets.xcassets/AppIcon.appiconset/` from the iconset.

### After adding or removing Swift files

Whenever you add, rename, or delete a `.swift` file, regenerate the Xcode project:

```bash
xcodegen generate
```

Then reopen the project in Xcode.

## Code Style

- **Swift conventions** — follow standard Swift naming and formatting
- **No external Swift dependencies** — the app uses only system frameworks (SwiftUI, WebKit, Quartz) and bundled JS/CSS
- **Keep it simple** — this is a focused viewer app; avoid adding editing features or heavy abstractions
- **Organize by MARK comments** — use `// MARK: -` to section code within files

## Submitting Changes

1. Create a branch from `main`:
   ```bash
   git checkout -b feature/your-feature-name
   ```

2. Make your changes and test by building and running in Xcode (`Cmd + R`)

3. Commit with a clear message:
   ```bash
   git commit -m "Add description of what you changed"
   ```

4. Push and open a Pull Request:
   ```bash
   git push origin feature/your-feature-name
   ```

5. Describe what you changed and why in the PR description

## Reporting Issues

<!-- TODO: Replace with actual repo URL -->
Open an issue at [GitHub Issues](https://github.com/your-username/markdown-viewer/issues) with:
- What you expected to happen
- What actually happened
- Your macOS version
- Steps to reproduce
