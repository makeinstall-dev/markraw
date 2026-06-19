# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

Run `make help` to list every target. The full set:

```bash
# Setup & build
make setup          # First time: install xcodegen (Homebrew) + generate .xcodeproj
make generate       # Regenerate .xcodeproj after editing project.yml or adding/removing .swift files
make build          # Build debug
make build-release  # Build universal (arm64 + x86_64) release
make clean          # Wipe DerivedData and kill a running app
make clean-build    # clean + build (fixes stale caches)
make test           # Run unit tests

# Run
make open           # Open the project in Xcode (then Cmd+R)
make run            # Build + launch from the terminal (logs visible in terminal)
make run-bg         # Build + launch non-blocking

# Icon
make icon              # Regenerate the app icon from scripts/generate-icon.swift
make icon-cache-clear  # Force macOS to refresh the cached icon (needs sudo)

# Version & release (see "Version & Release" below)
make version        # Show current version + build number
make bump-patch     # Bump version (also bump-minor / bump-major); regenerates the project
make dist           # Build release + create Markraw.zip
make install        # Build release + copy to /Applications
make release-notes  # Print release notes from commits since the last tag
make prepare        # Update CHANGELOG, commit, build release zip
make release        # Tag, push, create GitHub Release

# Troubleshooting
make ql-reset       # Reset the QuickLook daemon (spacebar preview not refreshing)
make ql-clean       # Unregister stale QuickLook extensions from old/renamed dev builds
make help           # List all targets
```

Or open in Xcode (`make open`) and use Cmd+R. Select the **Markraw** scheme (not QuickLookExtension).

`make` commands use only `$(HOME)`-relative and standard macOS paths, so they work for any contributor. `make release` defaults to `gh p` (the maintainer's `gh` alias for account selection); contributors using the standard CLI can override with `make release GH=gh`.

## Project Generation

The Xcode project is generated from `project.yml` using [xcodegen](https://github.com/yonaskolb/XcodeGen). Never edit `.xcodeproj` directly — edit `project.yml` and run `make generate`. Root-level files (Makefile, docs, scripts) must be listed under `fileGroups` in `project.yml` to appear in Xcode.

## Architecture

**Rendering pipeline:** User opens `.md` file → `AppState` opens a `TabState` → `TabState` reads file content → `MarkdownWebView` builds an HTML page using `marked.js` (GFM parser) + `highlight.js` (syntax highlighting) + GitHub CSS → loaded into `WKWebView` via `loadFileURL`. All rendering happens in JavaScript inside the WebView.

**Edit pipeline:** User toggles edit mode (Cmd+E) → `MarkdownEditorView` (`NSViewRepresentable` wrapping `NSTextView`) displays raw markdown → applies regex-based syntax highlighting inline (no separate highlighter class) → edits update `AppState.selectedContent` (debounced 300ms) → preview updates live in split mode. Cmd+S saves to disk.

### Directory Structure

```
Markraw/
├── MarkrawApp.swift                 # App entry, AppDelegate, menu commands/shortcuts, CLIInstaller, AboutWindow, HelpWindow
├── AppState.swift                   # ObservableObject: tab management, file selection, navigation, edit/save, folder scanning
├── MainView.swift                   # Top-level router: WelcomeView vs BrowserView, command palette overlay
├── MarkdownWebView.swift            # NSViewRepresentable wrapping WKWebView, link interception, in-file search
├── Preferences.swift                # AppTheme, MarkdownTheme enums, ThemeColors struct
├── SettingsView.swift               # Settings tabs (Appearance, Content, General), excluded folders chip editor
├── Views/
│   ├── BrowserView.swift            # Activity bar + sidebar + tab bar + detail area, toolbar, view mode picker
│   ├── SidebarView.swift            # File filter, sort menu, Favorites/Recents/Files sections, folder trees
│   ├── TabBarView.swift             # Horizontal tab bar with close buttons, context menu (Close/Close Others/Close All)
│   ├── ActivityBarView.swift        # Vertical icon strip: Explorer, Search, Favorites (switches sidebar panel)
│   ├── QuickOpenView.swift          # Cmd+P overlay: fuzzy file search, keyboard navigation (up/down/enter/esc)
│   ├── GlobalSearchView.swift       # Search file contents across all folders, results grouped by file with line previews
│   ├── FavoritesPanelView.swift     # Favorites sidebar panel (star icon in activity bar)
│   ├── MarkdownEditorView.swift     # NSViewRepresentable wrapping NSTextView, syntax highlighting, edit mode
│   ├── MarkdownPreviewView.swift    # Wrapper around MarkdownWebView with TOC scroll binding
│   ├── FolderTreeView.swift         # Folder/subfolder DisclosureGroup trees with context menus
│   ├── WelcomeView.swift            # Welcome screen with Open File/Folder cards and drag-drop zone
│   ├── TOCView.swift                # Table of contents panel (right sidebar)
│   └── SearchInFileField.swift      # Toolbar search field for in-file text search
├── Models/
│   ├── TabState.swift               # Per-tab state: fileURL, content, back/forward stacks, TOC, WKWebView ref
│   ├── FavoritesStore.swift         # ObservableObject persisting favorite file paths via @AppStorage
│   ├── FileTreeNode.swift           # Tree structure built from flat [MarkdownFileItem], recursive fileCount
│   ├── SidebarPanel.swift           # Enum: explorer, search, favorites (activity bar panels)
│   ├── SortOrder.swift              # Enum: nameAscending, nameDescending, dateNewest, dateOldest
│   ├── ViewMode.swift               # Enum: preview, edit, split (cycles via .next)
│   └── SearchResult.swift           # SearchResult and SearchMatch structs for global search
├── Helpers/
│   ├── DropHandler.swift            # handleFileDrop() + View extension for selectionDisabled availability
│   └── FuzzyMatch.swift             # Token-based fuzzy matching for command palette (exact > prefix > contains)
├── Services/
│   ├── FileSearchService.swift      # Async file content search across all open folders (cancellable Task)
│   └── FileScanner.swift            # Scans folders for .md files with modification dates, respects exclusions
├── Info.plist
├── Assets.xcassets/
└── Resources/                       # CSS/JS bundled into HTML (shared with QuickLookExtension)
    ├── github-markdown.css
    ├── github-highlight.css / github-highlight-dark.css
    ├── highlight.min.js
    └── marked.min.js

MarkrawTests/
├── TOCItemTests.swift
├── FileTreeNodeTests.swift
├── AppStateTests.swift
├── SlugTests.swift
├── TabStateTests.swift
├── FavoritesStoreTests.swift
├── FuzzyMatchTests.swift
├── FileSearchServiceTests.swift
├── FileScannerTests.swift
└── LinkRoutingTests.swift

QuickLookExtension/
├── PreviewViewController.swift      # Independent HTML generation (uses prefers-color-scheme media queries)
├── Info.plist
└── QuickLookExtension.entitlements
```

### Key Files

- `MarkrawApp.swift` — App entry point, `AppDelegate` (handles `open -a` and file open events), menu commands/shortcuts (including tab commands and edit mode), `CLIInstaller` (markraw tool), `AboutWindow`, `HelpWindow` (keyboard shortcuts reference)
- `AppState.swift` — Single `ObservableObject` shared via `@EnvironmentObject`. Manages tabs (open, close, cycle), file selection with unsaved-changes guards, navigation history (delegated to active `TabState`), edit mode (save, discard, check changes), folder scanning, sort order, recent files (last 10). Note: `restoreSession`/`saveSession` exist as no-op hooks — session persistence is currently disabled (the app starts fresh each launch).
- `MainView.swift` — Minimal router: shows `WelcomeView` or `BrowserView` based on `hasSidebarContent`. Hosts the Quick Open (Cmd+P) overlay.
- `BrowserView.swift` — Main workspace layout: `ActivityBarView` | sidebar (switches between Explorer/Search/Favorites) | `DraggableDivider` | `TabBarView` + detail area. Detail area shows view mode content (preview/edit/split) with unsaved-changes banner and TOC panel.
- `MarkdownWebView.swift` — `NSViewRepresentable` wrapping `WKWebView`. Writes a temp HTML file next to the markdown file so `loadFileURL` can resolve relative images. A JS click handler intercepts every link, scrolls in-page anchors itself, and posts other links to a `linkClick` `WKScriptMessageHandler`; the Coordinator's `routeLinkClick` then routes them (local `.md` → app navigation, other local files & web/mail/tel → default app via `NSWorkspace`). The `decidePolicyFor` navigation delegate reuses `routeLinkClick` as a fallback for navigations the JS handler doesn't catch. Search runs via `evaluateJavaScript` without reload.
- `TabState.swift` — Per-tab `ObservableObject`: owns `fileURL`, `content`, `contentOnDisk`, `backStack`/`forwardStack`, `tableOfContents`, and a weak `WKWebView` reference. Each tab has independent navigation history.

### Three Targets in `project.yml`

- `Markraw` — main app
- `QuickLookExtension` — Finder spacebar preview (shares `Markraw/Resources/` for CSS/JS). Has its own `PreviewViewController.swift` with independent HTML generation (uses `prefers-color-scheme` media queries instead of explicit theme). QuickLook only uses this extension when Markraw is the handler for `.md`, so the main app declares `LSHandlerRank = Owner` for `net.daringfireball.markdown`; the extension's `QLSupportedContentTypes` lists only `net.daringfireball.markdown` (claiming `public.plain-text` makes macOS skip the extension and fall back to raw text).
- `MarkrawTests` — unit tests (100 tests covering TOCItem, FileTreeNode, AppState, slugify, TabState, FuzzyMatch, FavoritesStore, FileSearchService, FileScanner, and link routing)

## Key Patterns

- **Tab-based architecture** — Each open file gets a `TabState` (ObservableObject). `AppState` manages the tab array and `activeTabID`. Properties like `selectedFileURL`, `selectedContent`, `canGoBack`, `tableOfContents` are shims that delegate to the active tab. Session persistence is currently disabled — `AppState.restoreSession`/`saveSession` are no-op hooks, so the app starts with no tabs each launch.
- **Sidebar selection uses a custom `Binding`** (in `SidebarView`) instead of `onChange` — this allows navigation history to capture the previous file before `selectedFileURL` changes. The binding also checks for unsaved changes before navigating.
- **Activity bar + sidebar panels** — `SidebarPanel` enum (explorer/search/favorites) controls which view appears in the sidebar. Clicking the same panel icon toggles sidebar visibility. Layout: `ActivityBarView` (44px) | sidebar (resizable 200-400px via `DraggableDivider`) | detail.
- **File tree** is built from flat `[MarkdownFileItem]` into `[FileTreeNode]` via `FileTreeNode.buildTree()`. Uses recursive `DisclosureGroup` (not `OutlineGroup`) so folder labels are clickable to expand/collapse at every level.
- **Favorites** stored via `FavoritesStore` (`@AppStorage("favoritePaths")` as comma-separated paths). Toggle via right-click context menu on files. Shown in sidebar's Favorites section and in the dedicated Favorites panel.
- **Quick Open** (`Cmd+P`, `QuickOpenView`) overlays the main view for fuzzy file search ("Go to file"). Uses `fuzzyMatch()` from `Helpers/FuzzyMatch.swift` — splits query into tokens, all must match (case-insensitive), scores: exact > prefix > contains.
- **Global search** (`GlobalSearchView` in search panel) reads file contents, finds matches with line numbers, groups by file. Uses `FileSearchService` (cancellable async `Task`) with 300ms debounce.
- **Edit mode** cycles preview → edit → split via `ViewMode.next`. `MarkdownEditorView` wraps `NSTextView` and applies regex-based syntax highlighting inline (no separate highlighter class). Text changes are debounced (300ms for binding, 200ms for highlighting). Unsaved state tracked by comparing `content` vs `contentOnDisk`.
- **TOC** is cached in `TabState.tableOfContents` (rebuilt on file load, not computed on every render). In split mode, TOC updates live as you type. Scrolling uses `tabState.scrollToWebView(anchor:)` which calls `evaluateJavaScript` directly on the stored `WKWebView` reference.
- **Excluded folders** config uses `@AppStorage("excludedFolders")` as a comma-separated string. No `.skipsHiddenFiles` — the excluded list is the single source of truth for which folders to skip.
- **Sort order** uses `@AppStorage("sortOrder")` — options: name ascending/descending, date newest/oldest. Applied in `SidebarView.sortedFiles()`.
- **Recent files** tracked in `@AppStorage("recentFiles")` as JSON array of paths (max 10). Shown in sidebar Recents section.
- **Themes** are independent: app theme (`preferredColorScheme`) and markdown theme (CSS colors injected into HTML) can differ.
- **Heading IDs** are generated by a custom `marked.js` renderer in the HTML template (GitHub-style slugs). The TOC parser in Swift (`TOCItem.extract`) uses matching slug logic and skips fenced code blocks.
- **File scanning** lives in `FileScanner.scanFiles(in:excludedFolders:includeAllFiles:)` — returns `MarkdownFileItem`s with `modificationDate` for sort-by-date support. It only calls `enumerator.skipDescendants()` for excluded *directories*, not excluded files like `.DS_Store` (doing so would drop sibling folders).

## Version & Release

```bash
make version        # Show current version
make bump-minor     # 1.0.0 → 1.1.0 (updates project.yml, regenerates .xcodeproj)
make prepare        # Update CHANGELOG.md from commits, build universal zip, commit
make release        # Tag, push, create GitHub Release (uses `gh p`; override with GH=gh)
```

Version is defined in `project.yml` under `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` (both targets must match). The `make bump-*` commands update both targets automatically.

## GitHub CLI

`make release` defaults to `gh p` — a `gh` alias the maintainer uses to select the correct account for this repo. Contributors using the standard CLI can override per-invocation: `make release GH=gh`.
