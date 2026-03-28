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
   git clone https://github.com/carlosrberto/markdown-viewer.git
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
| `MarkdownViewerApp.swift` | App entry point, `AppDelegate` for handling file/folder open events, `CLIInstaller` for the `mdv` command line tool, `AboutWindow` for the About screen |
| `AppState.swift` | Observable state: open folders, file scanning, selection, navigation history, auto-rescan |
| `MainView.swift` | All UI views: welcome screen, sidebar with file filter, folder tree, file preview, toolbar (back/forward, refresh, search) |
| `MarkdownWebView.swift` | `NSViewRepresentable` wrapping `WKWebView` for Markdown rendering, in-file search highlighting, link interception |
| `Preferences.swift` | `AppTheme` and `MarkdownTheme` enums with color definitions |
| `SettingsView.swift` | Settings dialog (themes, ignored folders, CLI tool install/uninstall) |
| `QuickLookExtension/` | Finder spacebar preview extension |
| `scripts/generate-icon.swift` | Swift script to regenerate the app icon |

## How It Works

1. User opens a `.md` file or folder
2. `AppState` scans for Markdown files (respecting the excluded folders list)
3. Files are displayed in a tree-structured sidebar (`OutlineGroup` / `DisclosureGroup`)
4. When a file is selected, its content is read and passed to `MarkdownWebView`; the previous file URL is pushed onto the back stack for navigation history
5. `MarkdownWebView` builds an HTML page with `marked.js` (Markdown parser) + `highlight.js` (syntax highlighting) + GitHub CSS
6. The HTML is loaded into a `WKWebView` via `loadHTMLString`
7. The `Coordinator` (WKNavigationDelegate) intercepts link clicks: external URLs open in the default browser, local `.md` links are resolved relative to the current file and opened in the app
8. In-file search is handled by injecting JavaScript (`searchInPage`/`clearSearch`) that walks the DOM text nodes and wraps matches in `<mark>` elements
9. When the app regains focus (`didBecomeActiveNotification`), `AppState.rescanAllFolders()` updates the sidebar with any filesystem changes

## Making Changes

### Adding a new Markdown theme

1. Add a new case to the `MarkdownTheme` enum in `Preferences.swift`
2. Define its `colors` (background, foreground, code background, etc.)
3. It will automatically appear in the Settings dialog

### Modifying the sidebar

The sidebar views are in `MainView.swift`:
- `SidebarView` — contains the file filter search field at the top, followed by the file list with standalone files and folder trees; supports drag and drop via `.onDrop`
- `FolderTreeView` — expandable folder with `DisclosureGroup`; folder label click toggles expand/collapse; right-click context menu with Refresh and Remove
- `RecursiveTreeView` / `SubfolderTreeView` — render nested folder trees with clickable expand/collapse at every level
- `FileTreeNode` — tree data model built from flat file lists; includes a `fileCount` computed property for recursive file counts displayed as badges on subfolders

### Modifying the toolbar

The toolbar is defined in `BrowserView` (in `MainView.swift`):
- **Navigation group** (`.navigation` placement) — Back, Forward, and Refresh buttons all grouped together
- **Automatic group** — `SearchInFileField` custom view for in-file search (uses `textBackgroundColor` for a native look)
- Keyboard shortcuts for navigation actions are registered in `MarkdownViewerApp.swift` under `CommandGroup(after: .toolbar)`
- Search shortcuts (`Cmd+F` for in-file search, `Cmd+Shift+F` for file filter) are registered under `CommandGroup(after: .textEditing)` and use `focusContentSearch` / `focusFileSearch` published properties on `AppState`

### Modifying the sidebar file filter

The file filter search field is part of `SidebarView` (in `MainView.swift`), placed at the top of the sidebar above the file list. It filters both standalone files and folder contents using a `searchText` state variable.

### Modifying link handling

Link interception lives in `MarkdownWebView.Coordinator`:
- `decidePolicyFor navigationAction` — routes external URLs to `NSWorkspace.shared.open()` and local `.md` links to `AppState.navigateToLocalMdFile()`
- Supported external schemes: `http`, `https`, `mailto`
- Local link resolution: the relative path is resolved against the directory of the currently viewed file

### Modifying the About screen

The About window is defined in `MarkdownViewerApp.swift` as `AboutWindow` (static helper) and `AboutView` (SwiftUI view). It is shown from the **Markdown Viewer > About Markdown Viewer** menu item via `CommandGroup(replacing: .appInfo)`. The view displays the app icon, name, version, build number, author link, and GitHub repository link.

### Modifying the CLI tool (mdv)

The CLI script is generated inline in `CLIInstaller.scriptContent` (in `MarkdownViewerApp.swift`). It uses `open -a "MarkdownViewer"` with a fallback to `open -a "Markdown Viewer"` to handle both the Xcode build name and the `/Applications` install name. The script validates file existence before opening and prints error messages to stderr. The Settings view (`SettingsView.swift`) uses a `cliToggle` state variable to force an immediate UI update after install or uninstall.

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
make generate
```

Then reopen the project in Xcode.

## Make Commands

The project uses a Makefile for common tasks. Run `make help` to see all commands.

### Daily development

```bash
make setup          # First time: install xcodegen and generate project
make open           # Open in Xcode
make run            # Build and launch from the terminal
make build          # Build without launching
make clean          # Wipe build cache (DerivedData)
make clean-build    # Clean + rebuild
```

### Versioning

```bash
make version        # Show current version and build number
make bump-patch     # Bug fix:      1.0.0 → 1.0.1
make bump-minor     # New feature:  1.0.0 → 1.1.0
make bump-major     # Breaking:     1.0.0 → 2.0.0
```

Each bump command automatically:
- Updates the version and build number in `project.yml`
- Regenerates the Xcode project

### Releasing

```bash
make bump-minor     # 1. Pick patch/minor/major
make prepare        # 2. Update CHANGELOG, commit, build release zip
make release        # 3. Tag, push, and create GitHub Release
```

`make prepare` generates the CHANGELOG from git commits since the last tag, builds the release zip, and commits everything. `make release` creates the git tag, pushes to GitHub, and creates a GitHub Release with the zip attached.

For the very first release (already at 1.0.0), skip the bump step.

### Testing a Clean Install

When distributing the app, it helps to verify the install experience as a new user would see it. You can't fully simulate this on your development machine (macOS caches app registrations, icons, QuickLook extensions, etc.), but here are your options:

**Option 1: Test on another Mac (best)**

The most reliable test. Send the zip to another Mac (AirDrop, Slack, email) and go through the full install:

1. Build the release zip: `make dist`
2. Send `MarkdownViewer.zip` to the other Mac
3. Verify: unzip, right-click > Open (Gatekeeper prompt), app icon, QuickLook (press Space on a `.md` file), drag and drop, CLI install from Settings

The release zip is a Universal binary (ARM + Intel), so it works on both Apple Silicon and Intel Macs.

**Option 2: Test locally with cache clearing**

1. Uninstall the CLI tool (Settings > Command Line Tool > Uninstall)
2. Remove the app from `/Applications` if previously copied there
3. Clear caches:
   ```bash
   make clean
   make icon-cache-clear
   make ql-reset
   ```
4. Test from the release zip:
   ```bash
   make dist
   cd /tmp
   unzip -o ~/projects/markdown-viewer/MarkdownViewer.zip
   open MarkdownViewer.app
   ```

**Option 3: Use a macOS virtual machine**

For a truly clean environment:

- **VirtualBuddy** (free) — easiest way to run a macOS VM on Apple Silicon
- **UTM** (free) — more powerful, supports macOS VMs on Apple Silicon

**Verification checklist:**

- [ ] App opens after right-click > Open (Gatekeeper approval)
- [ ] App icon shows correctly in Dock and Finder
- [ ] Opening a `.md` file works (drag and drop or File > Open)
- [ ] Opening a folder shows the sidebar tree
- [ ] QuickLook works (select `.md` in Finder, press Space) — requires launching the app once first
- [ ] Dark mode and theme switching work
- [ ] CLI tool installs from Settings and `mdv` command works

### Other useful commands

```bash
make dist              # Build release + create zip for sharing
make install           # Build release + copy to /Applications
make icon              # Regenerate app icon
make icon-cache-clear  # Fix macOS showing old icon
make ql-reset          # Fix QuickLook not working
make release-notes     # Preview auto-generated release notes
```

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

Open an issue at [GitHub Issues](https://github.com/carlosrberto/markdown-viewer/issues) with:
- What you expected to happen
- What actually happened
- Your macOS version
- Steps to reproduce
