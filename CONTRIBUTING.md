# Contributing to Markraw

Thanks for your interest in contributing. This guide covers setting up the project and how the code is organized.

## Prerequisites

- **macOS 13.3+** (Ventura 13.3 or later)
- **Xcode 15+** (install from the Mac App Store)
- **xcodegen** — install via Homebrew:
  ```bash
  brew install xcodegen
  ```

## Getting Started

1. **Clone the repo:**
   ```bash
   git clone https://github.com/carlosrberto/markraw-app.git
   cd markraw-app
   ```

2. **Run first-time setup** (installs xcodegen + git hooks, generates the Xcode project):
   ```bash
   make setup
   ```

3. **Open in Xcode:**
   ```bash
   make open
   ```

4. **Build and run:** Press `Cmd + R` in Xcode. Make sure the **Markraw** scheme is selected (not QuickLookExtension). Or run `make run` to build and launch from the terminal.

## Project Overview

The codebase is organized into five directories under `Markraw/` (`Views/`, `Models/`, `Helpers/`, `Services/`, `Stores/`):

### Root Files

| File | Purpose |
|---|---|
| `project.yml` | Xcode project definition (used by xcodegen) |
| `MarkrawApp.swift` | App entry point + `AppDelegate` (file/folder open events), `MarkrawCommands` menu commands and keyboard shortcuts |
| `WindowManager.swift` | App-level registry mapping windows ↔ per-window `AppState`, active (key) window tracking, and queued file-opens |
| `AppState.swift` | **Per-window coordinator** `ObservableObject`: owns the stores/services (Settings/Workspace/Tab + FileSystem/Dialog/FileWatcher seams), re-publishes their changes, and holds cross-cutting UI state + the unsaved-changes guard. Most methods are thin delegations. |
| `MainView.swift` | Always renders `BrowserView` (activity bar + sidebar + toolbar are always present); the welcome content shows in the detail area when no file is open. Hosts the Quick Open overlay. |
| `MarkdownWebView.swift` | `NSViewRepresentable` wrapping `WKWebView` for Markdown rendering, in-file search highlighting, link interception |
| `Preferences.swift` | `AppTheme`, `MarkdownTheme`, and `ExportTheme` enums with the `ThemeColors` struct |
| `SettingsView.swift` | Settings dialog with three tabs: Appearance (app/Markdown/export themes), Content (font-size and width sliders), General (language, ignored folders, CLI tool) |

### Views/ Directory

| File | Purpose |
|---|---|
| `BrowserView.swift` | Main workspace layout: activity bar + sidebar + tab bar + detail area, toolbar (nav buttons, view mode picker, search, TOC toggle) |
| `SidebarView.swift` | File filter (`Cmd + Option + F`), sort menu, standalone Files section, folder trees with drag-and-drop support (no Favorites section — favorites live in the Favorites panel) |
| `HelpWindow.swift` | `HelpWindow` (window controller) + `ShortcutsView` (keyboard shortcuts reference) |
| `AboutWindow.swift` | `AboutWindow` (window controller) + `AboutView` (About Markraw) |
| `TabBarView.swift` | Horizontal tab bar with file tabs, close buttons, hover states, context menu (Close/Close Others/Close All) |
| `ActivityBarView.swift` | Vertical icon strip (Explorer, Search, Favorites) that switches the sidebar panel |
| `QuickOpenView.swift` | Cmd+P "Quick Open" overlay: fuzzy file search with keyboard navigation (up/down/enter/escape) |
| `GlobalSearchView.swift` | Cross-file text search panel: search field, debounced async search, results grouped by file with line-number previews |
| `FavoritesPanelView.swift` | Favorites sidebar panel (the only place favorites are listed): shows starred files with parent folder context, including favorites whose folder isn't currently open |
| `MarkdownEditorView.swift` | `NSViewRepresentable` wrapping `NSTextView` for editing, with debounced syntax highlighting, in-file search highlighting + next/prev, and undo support |
| `MarkdownPreviewView.swift` | Wrapper around `MarkdownWebView` with TOC scroll anchor binding |
| `FolderTreeView.swift` | `DisclosureGroup`-based folder/subfolder trees with recursive file counts and context menus |
| `WelcomeView.swift` | Welcome screen with Open File/Folder cards and drag-drop zone |
| `TOCView.swift` | Table of contents panel (right sidebar) |
| `SearchInFileField.swift` | Toolbar search field for in-file text search, with prev/next chevron buttons, Enter/Shift+Enter navigation, and a `x / N` match counter |

### Stores/ Directory

| File | Purpose |
|---|---|
| `WorkspaceStore.swift` | `ObservableObject` owning open folders + standalone files and folder scanning |
| `TabStore.swift` | `ObservableObject` owning the tabs array, active selection, open/close/cycle, per-tab observation |

### Models/ Directory

| File | Purpose |
|---|---|
| `MarkdownFileItem.swift` | `MarkdownFileItem` and `OpenFolder` value types |
| `TOCItem.swift` | TOC entry + heading `extract`/`slugify` (matches the marked.js slugs) |
| `TabState.swift` | Per-tab `ObservableObject`: fileURL, content, contentOnDisk, TOC, weak WKWebView reference |
| `SettingsStore.swift` | Typed, injectable `UserDefaults`-backed settings (excludedFolders / sortOrder / showAllFiles / editorFontSize / previewFontSize / exportTheme + read-only appTheme / markdownTheme / contentMaxWidth / imageMaxWidth) |
| `FavoritesStore.swift` | `ObservableObject` persisting favorite file paths as a string array in UserDefaults (injectable `init(defaults:)`, standardized paths, migrates the legacy comma-joined format) |
| `FileTreeNode.swift` | Tree data model built from flat `[MarkdownFileItem]`, includes recursive `fileCount` |
| `SidebarPanel.swift` | Enum: `explorer`, `search`, `favorites` (activity bar panels) |
| `SortOrder.swift` | Enum: `nameAscending`, `nameDescending`, `dateNewest`, `dateOldest` |
| `ViewMode.swift` | Enum: `preview`, `edit`, `split` (cycles via `.next`) |
| `SearchNavigation.swift` | Next/prev in-file search match request (direction + monotonic token) |
| `AppLanguage.swift` | Enum: in-app language override (System + 15 languages) via `AppleLanguages` in `UserDefaults` |
| `SearchResult.swift` | `SearchResult` and `SearchMatch` structs for global search |

### Helpers/ Directory

| File | Purpose |
|---|---|
| `HTMLRenderer.swift` | Builds the rendered-markdown HTML page (marked.js + highlight.js + GitHub CSS); shared by `MarkdownWebView`, PDF export, and HTML export |
| `ImageInliner.swift` | Rewrites local markdown/HTML images to base64 `data:` URIs so exported HTML is self-contained |
| `FileSystemClient.swift` | File IO seam: protocol + `LiveFileSystem` + `InMemoryFileSystem` (test fake) |
| `CLIInstaller.swift` | Installs/uninstalls the `markraw` CLI (privileged via `NSAppleScript`) |
| `DropHandler.swift` | `handleFileDrop()` function for drag-and-drop, `View.if_available_selectionDisabled()` extension |
| `FuzzyMatch.swift` | Token-based fuzzy matching for Quick Open (scoring: exact > prefix > contains) |

### Services/ Directory

| File | Purpose |
|---|---|
| `DialogService.swift` | Protocol + `LiveDialogService` (NSOpenPanel/NSSavePanel/NSAlert) — keeps modals out of AppState |
| `FileWatcherService.swift` | FSEvents folder watcher with a debounced `onChange` closure (deinit-safe) |
| `FileSearchService.swift` | Async file content search across all open folders using cancellable `Task` |
| `PDFRenderer.swift` | PDF export seam: protocol + `LiveWebViewPDFRenderer` (off-screen `WKWebView.createPDF`) |
| `FileScanner.swift` | Scans folders for Markdown files with modification dates, respects excluded folder list |

(Editor syntax highlighting is implemented inline in `Views/MarkdownEditorView.swift`, not a separate service.)

### Other Directories

| Directory | Purpose |
|---|---|
| `QuickLookExtension/` | Finder spacebar preview extension with independent HTML generation |
| `MarkrawTests/` | Unit tests (`make test` output is the source of truth for the count): pure logic (TOCItem/slug, FileTreeNode, FuzzyMatch, FileScanner, ExportTheme, ImageInliner) + the stores/seams (SettingsStore, WorkspaceStore, TabStore, FileSystemClient, PDFRenderer) + AppState behavior/dialog/delete/rename/guard/PDF+HTML-export and WindowManager/AppLanguage coverage via fakes |
| `scripts/` | Icon generator (`generate-icon.swift`), DMG background generator (`generate-dmg-background.swift`), and changelog generator (`changelog.sh`) |

## How It Works

1. User opens a `.md` file or folder
2. `WorkspaceStore` scans for Markdown files (respecting the excluded folders list via `SettingsStore`) using `FileScanner`
3. Files are displayed in a tree-structured sidebar (`DisclosureGroup`-based)
4. When a file is selected, `TabStore` opens it in a tab (`TabState`). If a tab for that file already exists, it is selected instead of creating a new one.
5. `TabState` reads the file content and extracts the table of contents
6. `MarkdownWebView` builds an HTML page with `marked.js` (Markdown parser) + `highlight.js` (syntax highlighting) + GitHub CSS
7. The page is served from memory by `PreviewSchemeHandler` on the `markraw-preview:` scheme, at a URL that mirrors the file's path, so relative image paths resolve while nothing is written to disk ([0003](docs/decisions/0003-previews-are-served-from-memory-never-written-to-disk.md))
8. A JavaScript click handler in the page intercepts link clicks: in-page anchors scroll within the page, and every other link is posted to the `linkClick` `WKScriptMessageHandler`. The `Coordinator.routeLinkClick` then routes it — local `.md` files open in the app (resolved against the page's base URL, preserving subdirectories), and other local files plus web/mail/tel links open in the default app via `NSWorkspace`. The `WKNavigationDelegate` reuses the same routing as a fallback.
9. In-file search is handled by injecting JavaScript (`searchInPage`/`clearSearch`) that walks the DOM text nodes and wraps matches in `<mark>` elements
10. When the app regains focus (`didBecomeActiveNotification`), `AppState.rescanAllFolders()` updates the sidebar with any filesystem changes
11. Windows, folders and tabs are restored at launch when **Reopen windows and documents at launch** is on (the default); see [0010](docs/decisions/0010-session-restore-on-by-default-in-a-separate-restore-window-group.md).

## Running Tests

```bash
make test
```

This runs `scripts/check-docs.sh` (decision records and plans), then the full XCTest suite through `scripts/test.sh`, which prints one line per test class, each failure with its file, line and message, and the total (the count drifts; `make test` output is authoritative). xcodebuild's full output goes to `build/test.log`; `make test VERBOSE=1` prints it instead. It covers:
- `TOCItemTests` — heading extraction, fenced code block skipping, slug generation
- `FileTreeNodeTests` — tree building from flat file lists, file counts
- `AppStateTests` — file opening, folder management, navigation, link-target resolution
- `SlugTests` — GitHub-style heading slug generation
- `TabStateTests` — tab creation, navigation history, tab cycling
- `FavoritesStoreTests` — add/remove/toggle favorites, persistence, legacy migration, path normalization (isolated UserDefaults suites)
- `FuzzyMatchTests` — token matching, scoring, edge cases
- `FileSearchServiceTests` — content search, result grouping, Unicode match-range validity, cancellation
- `JSEscapeTests` — JS string-escaping helper (template-literal + single-quoted variants)
- `ThemeColorsTests` — NSColor hex parsing + theme background resolution
- `FileScannerTests` — folder scanning, exclusion handling (incl. excluded-file edge cases)
- `LinkRoutingTests` — local-markdown vs other link routing
- `FileSystemClientTests` — in-memory file system fake (read/write/exists)
- `SettingsStoreTests` — typed settings parse/persist (isolated UserDefaults suite)
- `WorkspaceStoreTests` — folder scan/add/rescan/remove, dedup, exclusions
- `TabStoreTests` — tab open/dedup/close-adjacent/close-others/close-all/cycle
- `AppStateBehaviorTests` — coordinator open/tabs/navigation/save (real temp dirs)
- `AppStateDeleteTests` — AppState sidebar delete flow (file/folder, via fake DialogService)
- `AppStateRenameTests` — AppState sidebar rename flow (file/folder, unsaved-edit guard, favorites reparent)
- `AppStateDialogTests` — dialog-driven methods via a scripted `FakeDialogService`
- `AppStatePDFExportTests` — PDF + HTML export orchestration via fake `PDFRenderer`/`DialogService`
- `ImageInlinerTests` — local images → base64 `data:` URIs
- `ExportThemeTests` — export-theme resolution + persistence
- `PanelDirectoryMemoryTests` — open/save panels remember their last directory independently
- `WindowManagerTests` — multi-window registry: register/unregister, active tracking, file-open routing
- `AppLanguageTests` — in-app language override (current/apply via isolated UserDefaults)
- `CoordinatorGuardTests` — unsaved-changes guard routing

## Making Changes

### Adding a new Markdown theme

1. Add a new case to the `MarkdownTheme` enum in `Preferences.swift`
2. Define its `colors` (background, foreground, code background, etc.)
3. It will automatically appear in the Settings dialog

### Modifying the sidebar

The sidebar views are in `Views/SidebarView.swift`:
- `SidebarView` — contains the file filter search field (focused by `Cmd + Option + F` via `appState.focusFileSearch`) and sort menu at the top, followed by the standalone **Files** section and folder trees; supports drag and drop via `.onDrop`. There is **no** Favorites section here — favorites live solely in `FavoritesPanelView`.
- `SectionHeader` — reusable header with icon, title, and count badge
- `FileRow` — row view for files in the sidebar

Favorites are surfaced separately in `Views/FavoritesPanelView.swift` (`FavoritesPanelView` + `FavoritePanelRow`), the Favorites activity-bar panel. Add a favorite by right-clicking a file row (folder tree / Files list), right-clicking a tab, or pressing `Cmd + D`; persistence is in `Models/FavoritesStore.swift`.

Folder tree views are in `Views/FolderTreeView.swift`:
- `FolderTreeView` — expandable top-level folder with `DisclosureGroup`; folder label click toggles expand/collapse; right-click context menu with Refresh and Remove
- `RecursiveTreeView` / `SubfolderTreeView` — render nested folder trees with clickable expand/collapse at every level; right-click a file for Add/Remove from Favorites and Reveal in Finder
- `FileTreeNode` (in `Models/FileTreeNode.swift`) — tree data model built from flat file lists; includes a `fileCount` computed property for recursive file counts displayed as badges on subfolders

### Modifying the toolbar

The toolbar is defined in `BrowserView` (in `Views/BrowserView.swift`):
- **Navigation group** (`.navigation` placement) — Back, Forward, and Refresh buttons
- **Automatic group** — View mode picker (segmented control for Preview/Edit/Split), `SearchInFileField` for in-file search, TOC toggle button
- Keyboard shortcuts for navigation, tabs, edit mode, and save are registered in `MarkrawApp.swift` under various `CommandGroup` blocks

### Modifying the tab bar

The tab bar is in `Views/TabBarView.swift`:
- `TabBarView` — horizontal scroll view of tab items, shown when tabs are non-empty
- `TabItemView` — individual tab with file name, close button (visible on hover/active), accent underline for active tab, context menu

Tab state management is in `Models/TabState.swift` (per-tab) and `Stores/TabStore.swift` (the tab array + active selection); `AppState` delegates to the store.

### Modifying the activity bar

The activity bar is in `Views/ActivityBarView.swift`:
- `ActivityBarView` — vertical stack of `ActivityBarButton` items, one per `SidebarPanel` case
- `ActivityBarButton` — icon button with active indicator (accent bar on left edge), hover state
- Clicking the active panel toggles sidebar visibility; clicking a different panel switches to it

### Modifying Quick Open (Cmd+P)

The Quick Open overlay is in `Views/QuickOpenView.swift`:
- `QuickOpenView` — modal overlay with search field, filtered results list, keyboard navigation
- `QuickOpenRow` — row displaying file name and relative path
- Fuzzy matching logic is in `Helpers/FuzzyMatch.swift`

### Modifying global search

The global search panel is in `Views/GlobalSearchView.swift`:
- `GlobalSearchView` — search field with debounced query, result list
- `SearchResultFileSection` — expandable file group header with match count
- `SearchMatchRow` — individual match with line number and highlighted text
- Search logic is in `Services/FileSearchService.swift`

### Modifying the editor

The Markdown editor is in `Views/MarkdownEditorView.swift`:
- `MarkdownEditorView` — `NSViewRepresentable` wrapping `NSTextView` with monospaced font, line wrapping, padding
- `Coordinator` — handles `textDidChange` with debounced binding update (300ms) and syntax highlighting (200ms)
- Syntax highlighting rules live inline in `MarkdownEditorView.swift` (no separate highlighter class) — regex patterns for headings, bold, italic, code fences, inline code, links, list markers, blockquotes, horizontal rules

### Modifying the sidebar file filter

The file filter search field is at the top of `SidebarView` (in `Views/SidebarView.swift`), placed above the file list. It filters both standalone files and folder contents using a `searchText` state variable. The sort menu is adjacent to the filter field.

### Modifying link handling

Link interception lives in `MarkdownWebView.Coordinator`:
- A JavaScript click handler intercepts every link: in-page anchors scroll within the page, and every other link is posted to the `linkClick` `WKScriptMessageHandler`, which calls `routeLinkClick(_:)`
- `routeLinkClick(_:)` routes a URL: local `.md` files open in the app via `AppState.navigateToLocalMdFile()`; other local files plus `http`/`https`/`mailto`/`tel` open in the default app via `NSWorkspace`
- `decidePolicyFor navigationAction` reuses `routeLinkClick` as a fallback for navigations the JS handler doesn't catch
- Local link resolution: the relative path is resolved against the directory of the currently viewed file

### Concurrency

The project builds with `SWIFT_STRICT_CONCURRENCY: targeted` (set in `project.yml` for every target). Every `ObservableObject` that feeds SwiftUI is annotated `@MainActor`; pure helpers (`FileScanner`, `HTMLRenderer`, `JSEscape`, …) stay nonisolated so background work — the detached folder rescans in `WorkspaceStore` and the search engine in `FileSearchService` — remains legal. New code rule: annotate any new SwiftUI-facing store/service `@MainActor`, keep blocking work in `Task.detached` over value-type snapshots, and keep the build warning-free under targeted checking.

### Rendered-HTML security (CSP)

Both `MarkdownWebView` and `QuickLookExtension/PreviewViewController` inject a `<meta http-equiv="Content-Security-Policy">` tag into the HTML they generate (`connect-src 'none'`, `base-uri 'none'`, no remote script sources). The two CSPs are deliberately different: the app allows `img-src https:` (remote images are a feature; plaintext `http:` is blocked), while the QuickLook extension allows only `img-src file: data:` — a Finder preview must never phone home (tracking pixels). The extension still needs the `network.client` entitlement, because a sandboxed `WKWebView` can't launch its web content process without it (previews render blank); the CSP is what keeps it offline, so don't loosen it. If you change the bundled JS/CSS loading strategy, update the CSP `script-src`/`style-src`/`img-src`/`font-src` directives in both files to match. The `markraw` CLI installer (`Helpers/CLIInstaller.swift`) shell-quotes every path it passes into the privileged `do shell script` via `shellQuote()` — keep paths quoted when editing the install/uninstall commands.

**Every string interpolated into JavaScript must go through `Helpers/JSEscape.swift`** (shared with the QuickLook extension). Use `JSEscape.templateLiteral(_:)` for text placed inside a `` `...` `` template literal in the generated page (markdown content, file directory paths) and `JSEscape.singleQuoted(_:)` for `'...'` string arguments passed to `evaluateJavaScript` (search queries, anchor ids, scroll targets). Raw interpolation is script injection — a folder named `` doc`+alert(1)+`s `` would execute.

### Modifying the About screen

The About window is defined in `Views/AboutWindow.swift` as `AboutWindow` (static helper) and `AboutView` (SwiftUI view). It is shown from the **Markraw > About Markraw** menu item via `CommandGroup(replacing: .appInfo)`. The view displays the app icon, name, version, build number, author link, and GitHub repository link.

### Modifying the CLI tool (markraw)

The CLI script is generated inline in `CLIInstaller.scriptContent` (in `Helpers/CLIInstaller.swift`). It uses `open -a "Markraw"` to launch the app. The script validates file existence before opening and prints error messages to stderr. The Settings view (`SettingsView.swift`) uses a `cliToggle` state variable to force an immediate UI update after install or uninstall.

### Updating bundled resources

The CSS and JS libraries are in `Markraw/Resources/`. To update:
- `marked.min.js` — download from [marked on npm](https://www.npmjs.com/package/marked)
- `highlight.min.js` — download from [highlight.js](https://highlightjs.org/)
- `github-markdown.css` — download from [github-markdown-css](https://github.com/sindresorhus/github-markdown-css)

### Regenerating the app icon

```bash
cd /path/to/markraw-app
swift scripts/generate-icon.swift
iconutil -c icns AppIcon.iconset -o Markraw/Resources/AppIcon.icns
rm -rf AppIcon.iconset
```

Then update the PNGs in `Markraw/Assets.xcassets/AppIcon.appiconset/` from the iconset.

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
make setup          # First time: install xcodegen + create-dmg, set git hooks, generate project
make open           # Open in Xcode
make run            # Build and launch from the terminal
make build          # Build without launching
make test           # Check the docs, then run the unit tests (VERBOSE=1 for xcodebuild's output)
make clean          # Unregister old builds from macOS (all but installed copies), wipe this checkout's build cache (DerivedData)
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
make prepare        # 2. Update CHANGELOG, commit, build release zip + DMG
make release        # 3. Tag, push, and create GitHub Release (zip + DMG)
```

`make prepare` generates the CHANGELOG from git commits since the last tag, builds the release zip and DMG, and commits everything. `make release` creates the git tag, pushes to GitHub, and creates a GitHub Release with both artifacts attached.

For the very first release (already at 1.0.0), skip the bump step.

### Other useful commands

```bash
make dist              # Build release + create zip for sharing
make dmg               # Build release + create a drag-to-Applications DMG
make install           # Build release + copy to /Applications
make icon              # Regenerate app icon
make icon-cache-clear  # Fix macOS showing old icon
make ql-reset          # Fix QuickLook not working
make release-notes     # Preview auto-generated release notes
```

## Code Style

- **Swift conventions** — follow standard Swift naming and formatting
- **No external Swift dependencies** — the app uses only system frameworks (SwiftUI, WebKit, AppKit, Quartz) and bundled JS/CSS
- **Organize by directory** — views in `Views/`, models in `Models/`, helpers in `Helpers/`, services in `Services/`
- **Use `// MARK: -`** to section code within files
- **Keep files focused** — each file should have a clear, single responsibility
- **Write tests** — add unit tests in `MarkrawTests/` for new models, services, and helpers

## Submitting Changes

1. Create a branch from `main`:
   ```bash
   git checkout -b feature/your-feature-name
   ```

2. Make your changes and test by building and running in Xcode (`Cmd + R`)

3. Run the test suite:
   ```bash
   make test
   ```

4. Commit with a clear message:
   ```bash
   git commit -m "Add description of what you changed"
   ```

5. Push and open a Pull Request:
   ```bash
   git push origin feature/your-feature-name
   ```

6. Describe what you changed and why in the PR description

## Testing a Clean Install

When distributing the app, it helps to verify the install experience as a new user would see it. You can't fully simulate this on your development machine (macOS caches app registrations, icons, QuickLook extensions, etc.), but here are your options:

**Option 1: Test on another Mac (best)**

The most reliable test. Send the zip to another Mac (AirDrop, Slack, email) and go through the full install:

1. Build the release zip: `make dist`
2. Send `Markraw.zip` to the other Mac
3. Verify: unzip, right-click > Open (Gatekeeper prompt), app icon, QuickLook (press Space on a `.md` file), drag and drop, CLI install from Settings

The release zip is a Universal binary (ARM + Intel), so it works on both Apple Silicon and Intel Macs.

**Option 2: Test locally with cache clearing**

1. Uninstall the CLI tool (Settings > General > Command Line Tool > Uninstall)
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
   unzip -o ~/projects/markraw-app/Markraw-*.zip
   open Markraw.app
   ```

**Option 3: Use a macOS virtual machine**

For a truly clean environment:

- **VirtualBuddy** (free) — easiest way to run a macOS VM on Apple Silicon
- **UTM** (free) — supports macOS VMs on Apple Silicon

**Verification checklist:**

- [ ] App opens after right-click > Open (Gatekeeper approval)
- [ ] App icon shows correctly in Dock and Finder
- [ ] Opening a `.md` file works (drag and drop or File > Open)
- [ ] Opening a folder shows the sidebar tree
- [ ] Tabs work (open multiple files, close tabs) — note: session persistence is currently disabled, so the app starts with no tabs each launch
- [ ] Favorites work (right-click a file or tab / `Cmd + D` to star, check the Favorites panel)
- [ ] Edit mode works (Cmd+E to toggle, Cmd+S to save)
- [ ] Command palette works (Cmd+P to open, fuzzy search)
- [ ] Global search works (search panel in activity bar)
- [ ] QuickLook works (select `.md` in Finder, press Space) — requires launching the app once first
- [ ] Dark mode and theme switching work
- [ ] CLI tool installs from Settings and `markraw` command works

## Reporting Issues

Open an issue at [GitHub Issues](https://github.com/carlosrberto/markraw-app/issues) with:
- What you expected to happen
- What actually happened
- Your macOS version
- Steps to reproduce
