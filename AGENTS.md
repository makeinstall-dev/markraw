# AGENTS.md

This file provides project-wide guidance for AI coding agents (Claude Code, Codex, Aider, etc.) working with code in this repository. Claude Code reads it as `CLAUDE.md` via the symlink at the repo root.

## Build & Run

Run `make help` to list every target. The full set:

```bash
# Setup & build
make setup          # First time: install xcodegen + create-dmg (Homebrew) + git hooks + generate .xcodeproj
make hooks          # Install git hooks only (pre-push runs the test suite; sets core.hooksPath)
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
make dist           # Build release + create Markraw-<version>.zip
make dmg            # Build release + create a drag-to-Applications Markraw-<version>.dmg
make install        # Build release + copy to /Applications
make release-notes  # Print release notes from commits since the last tag
make prepare        # Update CHANGELOG, commit, build release zip + dmg
make release        # Tag, push, create GitHub Release (notes from CHANGELOG)
make undo-release   # Undo the last release (GitHub release, tag, zip, commit)

# Troubleshooting
make ql-reset       # Reset the QuickLook daemon (spacebar preview not refreshing)
make ql-clean       # Unregister stale QuickLook extensions from old/renamed dev builds
make help           # List all targets
```

Or open in Xcode (`make open`) and use Cmd+R. Select the **Markraw** scheme (not QuickLookExtension).

`make` commands use only `$(HOME)`-relative and standard macOS paths, so they work for any contributor. `make release` defaults to invoking gh with the maintainer's personal-account token (`GH_TOKEN=$(gh auth token --user carlosrberto) gh`) so it works in make's non-interactive shell; contributors using the standard CLI can override with `make release GH=gh`.

## Project Generation

The Xcode project is generated from `project.yml` using [xcodegen](https://github.com/yonaskolb/XcodeGen). Never edit `.xcodeproj` directly — edit `project.yml` and run `make generate`. Root-level files (Makefile, docs, scripts) must be listed under `fileGroups` in `project.yml` to appear in Xcode.

## Architecture

**Coordinator + stores:** `AppState` is a thin coordinator. It injects and owns focused stores/services — `SettingsStore`, `WorkspaceStore` (folders/scan), `TabStore` (tabs), plus the `FileSystemClient`, `DialogService`, and `FileWatcherService` seams — and re-publishes their `objectWillChange` so SwiftUI views (which observe `AppState` via `@EnvironmentObject`) refresh. Side effects (file IO, AppKit dialogs, FSEvents) live behind protocols so the logic is unit-testable with fakes.

**Multi-window:** each window owns its **own** `AppState` (an independent workspace — own folders, tabs, selection, view mode), created as a `@StateObject` in `WindowRootView` inside the `WindowGroup`. Only the `FavoritesStore` is shared app-wide (injected into every window's `AppState`); `SettingsStore`/`@AppStorage` are UserDefaults-backed so they sync automatically. An app-level `WindowManager` registry tracks all windows' states and the active (key) one — so the menu commands (`MarkrawCommands`, via `@FocusedObject`) act on the focused window, and the `AppDelegate` can route file-opens (to the front window), ⌘W (close active tab in the key window), and the unsaved-quit guard (aggregated across all windows). New Window is ⇧⌘N. Caveat: opening a file *externally* (Finder/`open -a`/CLI) spawns a new window — that's stock SwiftUI `WindowGroup` document-open behavior (the app declares it handles `.md`), pre-existing and independent of the per-window change.

**Rendering pipeline:** User opens `.md` file → `AppState` opens a `TabState` (via `TabStore`) → `TabState` reads file content (through `FileSystemClient`) → `MarkdownWebView` builds an HTML page using `marked.js` (GFM parser) + `highlight.js` (syntax highlighting) + GitHub CSS → served to `WKWebView` from memory by `PreviewSchemeHandler` (custom `markraw-preview:` scheme — nothing is written to disk). All rendering happens in JavaScript inside the WebView.

**Diagrams & math:** `Resources/markraw-render.js` (shared by the app page, which inlines it, and QuickLook, which loads it with `<script src>`) adds GitHub's syntax to marked — `$…$`/`` $`…`$ `` inline math, `$$…$$` and ` ```math ` display math, ` ```mermaid ` diagrams — as placeholders (`.math`, `pre.mermaid`); after each render `MarkrawRender.render(root)` lazily loads **KaTeX 0.16 / Mermaid 11** (vendored in `Resources/vendor/`, pinned + sha256-checked by `make vendor` → `scripts/vendor-libs.sh`; MIT, see `vendor/LICENSES`) **only if the document has math/diagrams**, from `markraw-preview://assets/…` (app) or the bundle's `vendor/` (QuickLook). ~3.5 MB of libraries are never inlined into ordinary pages. Inline-`$` rules: opening `$` not followed by whitespace, closing `$` not preceded by whitespace nor followed by a digit, `\$` literal (so `costs $5 and $10` stays text); a `$$` block can't span a blank line, and `TOCItem.mathBlockEnd` mirrors that rule so headings inside math don't enter the TOC. Rendered Mermaid SVGs are cached by source and swapped in synchronously (split-mode typing re-renders only changed diagrams; a diagram being edited keeps its previous drawing, dimmed, until the new one is ready). Mermaid runs with `securityLevel: 'strict'`, theme fixed per page load (`dark`/`default`; theme changes reload the page). When a render (incl. KaTeX fonts, which are `font-display:block`) finishes it sets `body[data-render-state="done"]`: `LiveWebViewPDFRenderer` polls that (50ms, 5s timeout) instead of a fixed delay, and in-file search / scroll-to-text wait for it too: every search, clear, and next/prev goes through `callAsyncJavaScript` → the page's `requestSearch(q)` / `requestSearchNavigation(d)`, which record the request synchronously, `await renderDone()` (bounded by a 5s `Promise.race`), and return `null` if a newer request arrived meanwhile (Swift ignores `null`) — so a clear can't be overtaken by a stale queued search. Search skips `.katex-mathml` (KaTeX's hidden duplicate), diagram SVGs and not-yet-rendered placeholders, so preview and editor counts agree for words in formulas; math that fails to render gets `.math-failed` and stays searchable. If `markraw-render.js` is missing, the page and QuickLook guard on `window.MarkrawRender` and fall back to plain rendering instead of blanking. HTML export inlines only what a document uses (`StandaloneLibraries`: Swift-side detection that's a superset of the JS rules, fence languages case-insensitive, KaTeX fonts → `data:` URIs, `scriptSafe` escaping `</script` and `<!--`) — a document with neither gets no library code. After `make vendor` upgrades, the "inlined libraries still render" test catches a `<!--` that lands inside a `/u` regex (where `<\!--` is a SyntaxError). **Minimum is macOS 13.3** (Safari 16.4 WebKit): Mermaid's bundle uses ES2022 class static blocks, so don't lower the deployment target below it, and don't use JS syntax newer than that WebKit.

**GitHub alerts:** `markraw-render.js` also turns top-level `> [!NOTE]`/`[!TIP]`/`[!IMPORTANT]`/`[!WARNING]`/`[!CAUTION]` blockquotes into GitHub's markup (`div.markdown-alert.markdown-alert-<type>` > `p.markdown-alert-title` with an inline Octicon SVG + English title), styled by the bundled `github-markdown.css`. A marked `processAllTokens` hook tags only top-level blockquotes (that's what keeps nested ones plain); the `blockquote` renderer strips the marker from the rendered first paragraph and falls back to a plain blockquote if it can't. GitHub's rules: marker alone on the first line, case-insensitive, needs a body, unknown type / trailing text → plain blockquote. The CSS takes alert colors from `prefers-color-scheme` (the app/OS appearance), so `HTMLRenderer` pins them per markdown theme on `.markdown-alert` (preview, PDF, and the standalone export); QuickLook follows the system appearance as before. Search counts the title (rendered text) and never the marker, so a search for the type word agrees with the editor's count over `[!NOTE]`. Tests: `AlertRenderTests`, `QuickLookHTMLTests`.

**Edit pipeline:** User toggles edit mode (Cmd+E) → `MarkdownEditorView` (`NSViewRepresentable` wrapping `NSTextView`) displays raw markdown → applies regex-based syntax highlighting inline (no separate highlighter class) → edits update `AppState.selectedContent` (debounced 300ms) → preview updates live in split mode. Cmd+S saves to disk.

### Directory Structure

```
Markraw/
├── MarkrawApp.swift                 # App entry: per-window WindowRootView (own AppState), MarkrawCommands (@FocusedObject menu), window-aware AppDelegate (open/⌘W/quit)
├── WindowManager.swift              # App-level registry: windows ↔ per-window AppState, active (key) window tracking, queued file-opens; WindowActivationObserver
├── AppState.swift                   # Per-window coordinator: owns the stores/services below, re-publishes their changes, holds cross-cutting UI state + the unsaved-changes guard
├── MainView.swift                   # Always renders BrowserView (welcome content shows in the detail area when no file is open); hosts Quick Open overlay
├── MarkdownWebView.swift            # NSViewRepresentable wrapping WKWebView, link interception, in-file search (HTML built by HTMLRenderer)
├── Preferences.swift                # AppTheme, MarkdownTheme, ExportTheme enums, ThemeColors struct
├── SettingsView.swift               # Settings tabs (Appearance, Content, General), excluded folders chip editor
├── Stores/
│   ├── WorkspaceStore.swift         # Open folders + standalone files + folder scanning (ObservableObject)
│   └── TabStore.swift               # Tabs array, active selection, open/close/cycle, per-tab observation
├── Services/
│   ├── DialogService.swift          # Protocol + LiveDialogService (NSOpenPanel/NSSavePanel/NSAlert; PanelDirectoryMemory remembers last open vs. save dir separately) — keeps modals out of AppState
│   ├── FileWatcherService.swift     # FSEvents wrapper with debounced onChange (deinit-safe), extracted from AppState
│   ├── FileSearchService.swift      # Async file content search across all open folders (cancellable Task)
│   ├── PDFRenderer.swift            # PDF export seam: protocol + LiveWebViewPDFRenderer (off-screen WKWebView.createPDF)
│   ├── PreviewSchemeHandler.swift   # WKURLSchemeHandler for `markraw-preview:` — `local` host: page from memory + local images confined to the readable root (no temp files); `assets` host: allowlisted bundled Mermaid/KaTeX files only
│   └── FileScanner.swift            # Scans folders for .md files with modification dates, respects exclusions
├── Helpers/
│   ├── HTMLRenderer.swift           # Builds the rendered-markdown HTML page (marked.js + highlight.js + GitHub CSS); shared by MarkdownWebView, PDF export, and HTML export (standalone mode)
│   ├── PreferencesMigration.swift   # One-time copy of the legacy `Markraw` defaults domain into the bundle-id domain (see Key Patterns)
│   ├── JSEscape.swift               # Escapes strings interpolated into JS (template-literal + single-quoted variants); shared with QuickLookExtension
│   ├── FrontMatter.swift            # Splits YAML front matter off a document and renders it as a metadata table (small YAML subset); shared with QuickLookExtension
│   ├── QuickLookHTML.swift          # The QuickLook preview page (compiled into the extension and the app, so tests can render it)
│   ├── StandaloneLibraries.swift    # HTML export: detects math/diagrams and inlines KaTeX (fonts as data: URIs) / Mermaid only when used
│   ├── ImageInliner.swift           # Rewrites local markdown/HTML images to base64 data: URIs so exported HTML is self-contained
│   ├── FileSystemClient.swift       # File IO seam: protocol + LiveFileSystem + InMemoryFileSystem (test fake); read/readData/write/writeData
│   ├── CLIInstaller.swift           # Installs/uninstalls the `markraw` CLI (privileged via NSAppleScript)
│   ├── DropHandler.swift            # handleFileDrop() + View extension for selectionDisabled availability
│   └── FuzzyMatch.swift             # Token-based fuzzy matching for Quick Open (exact > prefix > contains)
├── Models/
│   ├── MarkdownFileItem.swift       # MarkdownFileItem + OpenFolder value types
│   ├── TOCItem.swift                # TOC entry + heading extraction/slugify (matches marked.js slugs)
│   ├── TabState.swift               # Per-tab ObservableObject: fileURL, content, TOC, WKWebView ref
│   ├── SettingsStore.swift          # Typed, injectable UserDefaults settings (excludedFolders/sortOrder/showAllFiles/editorFontSize/previewFontSize/exportTheme + read-only appTheme/markdownTheme/contentMaxWidth/imageMaxWidth)
│   ├── FavoritesStore.swift         # ObservableObject persisting favorite file paths (string array in UserDefaults, injectable for tests)
│   ├── FileTreeNode.swift           # Tree structure built from flat [MarkdownFileItem], recursive fileCount
│   ├── SidebarPanel.swift           # Enum: explorer, search, favorites (activity bar panels)
│   ├── SortOrder.swift              # Enum: nameAscending, nameDescending, dateNewest, dateOldest
│   ├── ViewMode.swift               # Enum: preview, edit, split (cycles via .next)
│   ├── SearchNavigation.swift       # Next/prev match request (direction + monotonic token) for in-file search
│   ├── AppLanguage.swift            # Enum: in-app language override (system + 15 langs) via AppleLanguages in UserDefaults
│   └── SearchResult.swift           # SearchResult and SearchMatch structs for global search
├── Views/
│   ├── BrowserView.swift            # Activity bar + sidebar + tab bar + detail area, toolbar, view mode picker
│   ├── SidebarView.swift            # File filter (⌘⌥F), sort menu, standalone Files section, folder trees (no Favorites section — favorites live in the Favorites panel)
│   ├── TabBarView.swift             # Horizontal tab bar with close buttons, context menu (Close/Close Others/Close All)
│   ├── ActivityBarView.swift        # Vertical icon strip: Explorer, Search, Favorites (switches sidebar panel)
│   ├── QuickOpenView.swift          # Cmd+P overlay: fuzzy file search, keyboard navigation (up/down/enter/esc)
│   ├── GlobalSearchView.swift       # Search file contents across all folders, results grouped by file with line previews
│   ├── FavoritesPanelView.swift     # Favorites sidebar panel (star icon in activity bar)
│   ├── MarkdownEditorView.swift     # NSViewRepresentable wrapping NSTextView, inline syntax highlighting, edit mode
│   ├── MarkdownPreviewView.swift    # Wrapper around MarkdownWebView with TOC scroll binding
│   ├── FolderTreeView.swift         # Folder/subfolder DisclosureGroup trees with context menus (incl. Move Up/Down, Reorder Folders…)
│   ├── FolderReorderView.swift      # Sheet with a flat drag-reorderable list of root folders (macOS List can't reorder hierarchical rows in place)
│   ├── WelcomeView.swift            # Welcome screen with Open File/Folder cards and drag-drop zone
│   ├── TOCView.swift                # Table of contents panel (right sidebar)
│   ├── SearchInFileField.swift      # Toolbar search field for in-file text search
│   ├── HelpWindow.swift             # HelpWindow + ShortcutsView (keyboard shortcuts reference)
│   └── AboutWindow.swift            # AboutWindow + AboutView (About Markraw)
├── Info.plist
├── Markraw.entitlements             # App sandbox / capabilities entitlements
├── Localizable.xcstrings            # String Catalog: all UI strings, en source + 14 translations (see Localization)
├── InfoPlist.xcstrings              # String Catalog for Info.plist keys (localized NSHumanReadableCopyright)
├── Assets.xcassets/
└── Resources/                       # CSS/JS bundled into HTML (shared with QuickLookExtension)
    ├── github-markdown.css
    ├── github-highlight.css / github-highlight-dark.css
    ├── highlight.min.js
    ├── marked.min.js
    ├── markraw-render.js            # Math/mermaid/GitHub-alert marked extensions + lazy loader + rendering (shared with QuickLook)
    └── vendor/                      # Folder reference (keeps katex/fonts/ layout); `make vendor` regenerates it — never edit by hand
        ├── mermaid.min.js           # Mermaid 11 (MIT)
        ├── katex/                   # katex.min.js + katex.min.css + fonts/*.woff2 (KaTeX 0.16, MIT)
        ├── VERSIONS                 # Pinned versions + tarball sha256
        └── LICENSES

MarkrawTests/                        # 370+ tests (count drifts — `make test` is the source of truth)
├── SplitSearchRefreshTests.swift    # Real WKWebView: search count/marks/active index survive fast-path re-renders, scroll kept; editor active-index rule
├── AppStateBehaviorTests.swift      # Characterization tests for AppState (open/tabs/navigation/save)
├── AppStateDeleteTests.swift        # AppState sidebar delete flow (file/folder, via fake DialogService)
├── AppStateRenameTests.swift        # AppState sidebar rename flow (file/folder, unsaved-edit guard, favorites reparent)
├── AppStateDialogTests.swift        # AppState dialog-driven methods via a fake DialogService
├── AppStatePDFExportTests.swift     # PDF + HTML export orchestration via fake PDFRenderer + DialogService
├── ImageInlinerTests.swift          # Local images → base64 data: URIs (remote/data/missing left as-is)
├── PreviewSchemeHandlerTests.swift  # Scheme access rules (page / inside-folder / `..` / prefix-sibling / symlink escape) + URL mapping
├── PreviewSchemeRenderTests.swift   # Real WKWebView + PDF export through the scheme: inside image loads, outside blocked, no files written; PDF waits for render-state "done"
├── MermaidMathRenderTests.swift     # Real WKWebView: mermaid SVG/error box/cache, KaTeX + fonts, GitHub `$` rules table, search counts, CSP blocks folder scripts, standalone export
├── AlertRenderTests.swift           # Real WKWebView: GitHub alert markup per type, case-insensitive marker, not-an-alert cases, search, theme-pinned colors, standalone export
├── HTMLRendererTests.swift          # CSP (assets host, no unsafe-eval), standalone inlining only when used, script/style escaping
├── QuickLookHTMLTests.swift         # QuickLook page against the embedded extension's resources (math + mermaid, plain files load nothing)
├── PanelDirectoryMemoryTests.swift  # Open/save panels remember their last directory independently
├── ExportThemeTests.swift        # ExportTheme resolution + SettingsStore persistence
├── CoordinatorGuardTests.swift      # Unsaved-changes guard routing
├── SettingsStoreTests.swift / WorkspaceStoreTests.swift / TabStoreTests.swift   # Per-store tests
├── FileSystemClientTests.swift      # In-memory FileSystem fake (incl. move + removeItem)
├── AppLanguageTests.swift           # In-app language override (current/apply via isolated UserDefaults)
├── TabStateTests.swift / AppStateTests.swift / FileScannerTests.swift / FileSearchServiceTests.swift
├── LinkRoutingTests.swift / TOCItemTests.swift / SlugTests.swift
├── WindowManagerTests.swift         # Multi-window registry: register/unregister, active tracking, file-open routing + queueing
├── JSEscapeTests.swift              # JS string-escaping helper (template-literal + single-quoted variants)
├── ThemeColorsTests.swift           # NSColor hex parsing + ThemeColors.nsBackground resolution
├── TestSupport.swift                # Shared helpers (isolatedFavorites()/isolatedSettings() — throwaway UserDefaults per test)
├── PreferencesMigrationTests.swift  # Legacy-domain migration: every key copied, legacy wins, run-once flag, named-domain read, test-host skip; app/extension bundle ids
└── FileTreeNodeTests.swift / FuzzyMatchTests.swift / FavoritesStoreTests.swift

QuickLookExtension/
├── PreviewViewController.swift      # Loads `QuickLookHTML.page` (prefers-color-scheme media queries) with the bundle's resources as base URL
├── Info.plist
└── QuickLookExtension.entitlements
```

### Key Files

- `MarkrawApp.swift` — App entry point + `AppDelegate` (handles `open -a` and file open events); menu commands/shortcuts (tab commands, edit mode, etc.). The About/Help windows (`AboutWindow`/`HelpWindow`) and the `CLIInstaller` live in their own files now (`Views/`, `Helpers/`).
- `AppState.swift` — The per-window **coordinator**, one instance per window (a window's `WindowRootView` creates it as a `@StateObject` and shares it via `@EnvironmentObject`). Owns the injected stores/services (`SettingsStore`, `WorkspaceStore`, `TabStore`, `FileSystemClient`, `DialogService`, `FileWatcherService`, plus the shared `FavoritesStore` and `activeFileIsFavorite`/`toggleActiveFavorite`), re-publishes their `objectWillChange` so views observing AppState update, and holds cross-cutting UI state (view mode, alert flags, active sidebar panel) plus the unsaved-changes guard routing. Most of its methods are thin delegations to the stores; the heavier orchestrations live here too — the file/folder rename flow (favorites reparent, open-tab re-point, unsaved-edit alert) and the delete flow (close-orphan-tabs, scrub favorites/nav history, refuse if any tab is dirty) both go through `AppState` and call the `DialogService`/`FileSystemClient` seams. Session persistence is intentionally not implemented — the app starts fresh each launch.
- **Stores/services** — `WorkspaceStore` (folders/standalone files + scanning), `TabStore` (tab lifecycle), `SettingsStore` (typed UserDefaults settings), `FileSystemClient` (file IO seam), `DialogService` (AppKit panels/alerts seam), `FileWatcherService` (FSEvents). All injectable, so AppState's logic is unit-testable with in-memory/scripted fakes.
- `MainView.swift` — Always renders `BrowserView`, so the activity bar + sidebar + toolbar are always present. The welcome content (Open File / Open Folder cards, in `WelcomeView`) shows in `BrowserView`'s detail area when no file is open — so the cold-start state matches the no-file state. (There is no `hasSidebarContent` switch anymore; that accessor was removed.) Hosts the Quick Open (Cmd+P) overlay.
- `BrowserView.swift` — Main workspace layout: `ActivityBarView` | sidebar (switches between Explorer/Search/Favorites) | `DraggableDivider` | `TabBarView` + detail area. Detail area shows view mode content (preview/edit/split) with unsaved-changes banner and TOC panel.
- `MarkdownWebView.swift` — `NSViewRepresentable` wrapping `WKWebView`. Never writes files: each webview's `PreviewSchemeHandler` serves the page from memory at a `markraw-preview://local/<abs path of the .md>` URL that mirrors the file system, so relative images/links resolve against the document's folder as with `file:`. Non-page requests are served from disk only inside the *readable root* — `AppState.previewReadableRoot(for:)`: the outermost open sidebar folder containing the document (so a repo README can show `../../docs/img.png`), else the document's own folder for standalone files (component-wise prefix after resolving symlinks). Don't widen it beyond folders the user explicitly opened, since the CSP allows inline script + `https:` images, i.e. an exfiltration path. PDF export uses the same root; HTML export inlines images via `ImageInliner`, which isn't confined. `routeLinkClick` maps `markraw-preview:` URLs back to `file:` URLs first. (This replaced writing `.markraw-preview-<uuid>.html` next to the document, which leaked into users' folders, git status, and sync tools.) A JS click handler intercepts every link, scrolls in-page anchors itself, and posts other links to a `linkClick` `WKScriptMessageHandler`; the Coordinator's `routeLinkClick` then routes them (local `.md` → app navigation, other local files & web/mail/tel → default app via `NSWorkspace`). The `decidePolicyFor` navigation delegate reuses `routeLinkClick` as a fallback for navigations the JS handler doesn't catch. Search runs via `evaluateJavaScript` without reload.
- `TabState.swift` — Per-tab `ObservableObject`: owns `fileURL`, `content`, `contentOnDisk`, `tableOfContents`, and a weak `WKWebView` reference.

### Sandbox stance

The main app is **deliberately unsandboxed** (`Markraw/Markraw.entitlements` sets `com.apple.security.app-sandbox` to false): it's a direct-download developer tool whose core workflow is opening arbitrary folders and following FSEvents across them, which under the sandbox would require security-scoped bookmark ceremony for every folder and re-consent after relaunch. This also means the app is not App-Store-distributable as-is. The QuickLook extension **is** sandboxed (required for app extensions) with read-only access to the previewed file. It **does** carry `com.apple.security.network.client`, but only because a sandboxed `WKWebView` cannot launch its web content process without it (removing it in v1.8.0 made every preview render blank). Offline-ness is enforced by the page CSP instead (`img-src file: data:`, `connect-src 'none'`), so a Finder preview still never makes network requests. Don't add entitlements to either target without updating this rationale.

### Three Targets in `project.yml`

- `Markraw` — main app
- `QuickLookExtension` — Finder spacebar preview (shares `Markraw/Resources/` for CSS/JS). Its page (`Helpers/QuickLookHTML.swift`, compiled into both targets) is independent of `HTMLRenderer` (uses `prefers-color-scheme` media queries instead of explicit theme) but shares `markraw-render.js`; `Markraw/Resources` is a group except `vendor/`, which both targets include as a folder reference. QuickLook only uses this extension when Markraw is the handler for `.md`, so the main app declares `LSHandlerRank = Owner` for `net.daringfireball.markdown`; the extension's `QLSupportedContentTypes` lists only `net.daringfireball.markdown` (claiming `public.plain-text` makes macOS skip the extension and fall back to raw text).
- `MarkrawTests` — 370+ unit tests (count drifts; `make test` is authoritative). The pure logic (TOCItem/slug, FileTreeNode, FuzzyMatch, FileScanner, ExportTheme, ImageInliner) plus the decomposed stores/seams (SettingsStore, WorkspaceStore, TabStore, FileSystemClient, PDFRenderer) and AppState behavior/dialog/delete/rename/guard/PDF+HTML-export coverage via in-memory and scripted fakes.

## Key Patterns

- **Concurrency model** — the build uses `SWIFT_STRICT_CONCURRENCY: targeted` (all three targets, set in `project.yml`). Every SwiftUI-facing `ObservableObject` is `@MainActor`: `AppState`, `TabStore`, `WorkspaceStore`, `SettingsStore`, `TabState`, `FavoritesStore`, `WindowManager`, `FileSearchService`. Pure helpers stay nonisolated (`FileScanner`, `HTMLRenderer`, `JSEscape`, `FileSystemClient` implementations, `ImageInliner`, `FuzzyMatch`), which is what lets background work run legally: the only off-main code paths are the detached tasks inside `WorkspaceStore.rescanAll`/`rescanFolder` and `FileSearchService.search` (whose engine is `nonisolated static performSearch`). `FileWatcherService` is deliberately **not** `@MainActor` — its deinit-time `stop()` teardown couldn't call an isolated method — but is main-queue-by-construction (FSEvents stream bound to `DispatchQueue.main`, main-run-loop Timer), so its `onChange` is typed `@MainActor () -> Void` and invoked via `MainActor.assumeIsolated`. When adding a new store or service that feeds SwiftUI, annotate it `@MainActor`; put any blocking work in a `Task.detached` over value-type snapshots.
- **Multi-window** — Each window has its own `AppState` (`@StateObject` in `WindowRootView`), so windows are independent workspaces. `WindowManager.shared` (app-level) registers each window's state, tracks the active/key window (via `WindowActivationObserver` watching `NSWindow.didBecomeKeyNotification`), and queues file-opens that arrive before any window exists. Menu commands live in `MarkrawCommands` and target the focused window through `@FocusedObject` (published per window with `.focusedSceneObject`); they're disabled when no window is focused. `FavoritesStore` is the only shared state (injected into every `AppState`); favorite toggling for the active file is folded into `AppState.toggleActiveFavorite()`/`activeFileIsFavorite`. The `AppDelegate` is window-agnostic: it routes `open`/`open -a`/CLI files through `WindowManager.open` (front window, new tab), runs the ⌘W monitor against the key window's state, and aggregates the unsaved-quit guard across all windows. New Window = ⇧⌘N (Cmd+N stays New File). Note: externally opening a file still spawns a `WindowGroup` window (stock SwiftUI behavior for an app that declares it handles `.md`).
- **Tab-based architecture** — Each open file gets a `TabState` (ObservableObject). `TabStore` owns the tab array and `activeTabID` (open/close/cycle, per-tab observation); `AppState` delegates to it. Properties like `selectedFileURL`, `selectedContent`, `canGoBack`, `tableOfContents` are shims on `AppState` that delegate to the active tab. The close-with-unsaved guard and standalone-file cleanup on close stay in `AppState`. Session persistence is intentionally not implemented, so the app starts with no tabs each launch.
- **Decomposed stores + injectable seams** — `AppState(fileSystem:dialogs:settings:workspace:)` defaults to live implementations but accepts fakes. Tests construct `AppState`/stores with `InMemoryFileSystem`, a scripted `FakeDialogService`, and an isolated `UserDefaults` suite — no disk, no modal dialogs. Each store/service has its own test file.
- **Sidebar selection uses a custom `Binding`** (in `SidebarView`) instead of `onChange` — this allows navigation history to capture the previous file before `selectedFileURL` changes. The binding also checks for unsaved changes before navigating.
- **Activity bar + sidebar panels** — `SidebarPanel` enum (explorer/search/favorites) controls which view appears in the sidebar. Clicking the same panel icon toggles sidebar visibility. Layout: `ActivityBarView` (44px) | sidebar (resizable 200-400px via `DraggableDivider`) | detail.
- **File tree** is built from flat `[MarkdownFileItem]` into `[FileTreeNode]` via `FileTreeNode.buildTree()`. Uses recursive `DisclosureGroup` (not `OutlineGroup`) so folder labels are clickable to expand/collapse at every level.
- **Preferences domain** — `UserDefaults.standard` is the bundle-id domain **`com.carlosroberto.markraw`** (~/Library/Preferences/com.carlosroberto.markraw.plist). Up to 1.9.1 the app's `Info.plist` had no `CFBundleIdentifier`/`CFBundleExecutable`/`CFBundleName`/`CFBundlePackageType` (with `GENERATE_INFOPLIST_FILE: false`, Xcode adds none of them), so the bundle had no id and `.standard` was the process-name domain **`Markraw`**; Launch Services, the QuickLook parent/extension relationship and signing all lacked it too. The keys are now in `Markraw/Info.plist` as build-setting references (keep them; the extension's plist already had them). `PreferencesMigration.runAtLaunch()` — first line of `MarkrawApp.init`, before any store or `@AppStorage` reads — copies **every** key of the persistent `Markraw` domain (favorites, all settings, `AppleLanguages`, window frames, …; generic, no key list) into `.standard` once, then sets `migratedLegacyPreferencesDomain`. The legacy domain wins conflicts (it's what every shipped build used; the bundle-id file on the maintainer's machine was an empty dict) and is left in place for rollback. Skipped in the XCTest host. A migrated `AppleLanguages` is read by Foundation at process start, so a language override may only apply from the second launch after the upgrade. The unit-test host runs as `com.carlosroberto.markraw`, i.e. inside the real domain: any test `AppState` that changes a setting must use `isolatedSettings()` (as with `isolatedFavorites()`); the only thing a test run still writes there is AppKit's frame for the host window (harmless — the migration's legacy-wins rule would overwrite it).
- **Favorites** stored via `FavoritesStore` — a native string array under the `favoritePaths` UserDefaults key, holding standardized absolute paths (`standardizedFileURL.path`, applied uniformly across add/lookup/forget/reparent). The store takes an injectable `UserDefaults` (`init(defaults:)`) so tests run on isolated suites; a legacy comma-joined string value is migrated to the array format on first read. Toggle via right-click on a file row (folder tree or standalone Files list), right-click on a tab (`TabBarView`), or `⌘D` (File menu, label flips Add/Remove for the active file). Shown **only** in the dedicated Favorites panel (`FavoritesPanelView`, star icon in the activity bar) — there is no Favorites section in the Explorer sidebar. The panel lists a favorite even when its folder isn't open (falls back to a bare path), since it's a persistent bookmark.
- **Quick Open** (`Cmd+P`, `QuickOpenView`) overlays the main view for fuzzy file search ("Go to file"). Uses `fuzzyMatch()` from `Helpers/FuzzyMatch.swift` — splits query into tokens, all must match (case-insensitive), scores: exact > prefix > contains.
- **Global search** (`GlobalSearchView` in search panel) reads file contents, finds matches with line numbers, groups by file. `FileSearchService` splits into a pure engine — `performSearch(query:files:)`, synchronous and directly unit-testable, matching with `range(of:options:.caseInsensitive)` on the original line so ranges stay valid under Unicode case folds — and a thin async wrapper: `search(...)` runs the engine in a detached task and returns the `Task` so callers/tests can await completion. 300ms debounce in the view; `cancel()` stops the in-flight task and clears results.
- **Search matching is case- AND diacritic-insensitive everywhere** ("volatil" finds "volátil" and vice versa, Spotlight-style). Swift surfaces use `String.searchFoldingOptions`/`searchContains`/`searchFolded` from `Helpers/SearchFolding.swift` (in-file editor search, global search, sidebar filter, Quick Open); the preview's JS matcher implements the equivalent fold (`foldWithMap` in `HTMLRenderer`: NFD + combining-mark strip + lowercase, with a folded→original index map, since folding changes string lengths). Keep the two folds in agreement — preview and editor report the same match counts in split mode.
- **Three distinct search shortcuts** (all defined as `CommandGroup` buttons in `MarkrawApp.swift`; each search field's placeholder shows its shortcut):
  - `⌘F` — **Find in file**: focuses the in-file search field (`SearchInFileField`, placeholder `Search in file (⌘ F)`), enabled in all view modes (preview, edit, split). Drives `appState.focusInFileSearch`. The field highlights all matches in the active surface (the rendered `WKWebView` in preview/split, the `NSTextView` in edit/split), auto-scrolls to the first match, and shows a `x / N` counter. **Enter** jumps to the next match, **⇧+Enter** to the previous; chevron-up/down buttons in the field do the same. Navigation is dispatched via a `SearchNavigation` value (direction + monotonic token) held in `BrowserView` and forwarded down to `MarkdownWebView` (which calls the existing JS `nextMatch()`/`prevMatch()`) and `MarkdownEditorView` (whose coordinator stores `searchMatches: [NSRange]` + `activeMatchIndex` and applies active=orange / inactive=yellow background colors). Both surfaces report match count + active index back to `BrowserView` via an `onMatchUpdate` callback so the counter stays in sync. The editor re-runs highlighting only when the query or text changes (guarded by a `searchMatchesStale` flag) — not on every `updateNSView`, which would otherwise reset `activeMatchIndex` to 0 each time the counter updates. **Live edits keep search current:** `MarkdownWebView`'s fast path (same file, new content → `renderMarkdown` via JS, no navigation, so `didFinish` never fires) re-runs the active query itself right after the re-render (`Coordinator.applyLiveEdit` — the one fast-path method, also what the tests call — → `searchAfterRerender` → `refreshSearch` → `requestSearch(q, true)`): the active match keeps its index clamped to the new count and nothing scrolls; a query changed in the same update is a fresh search. The editor applies the same rule, but its `NSTextView` is reused across tabs, so it preserves only for the same query **and** the same document (`Coordinator.updateSearch(query:document:textChanged:)` / `preservesActiveMatch`, document = `documentURL` passed by `BrowserView`): typing and a reload from disk preserve (as the preview does), a tab switch starts at the first match and scrolls to it (as the preview's full reload does). Preserving by index means typing a new match above the active one moves the highlight — on both surfaces alike, accepted. `renderMarkdown` doesn't reset the scroll position, so typing in split mode doesn't move the preview.
  - `⌘⇧F` — **Find in all files**: shows the sidebar, switches `activeSidebarPanel = .search`, and sets `focusGlobalSearch` to focus `GlobalSearchView`'s field (placeholder `Search in all files (⌘ ⇧ F)`).
  - `⌘⌥F` — **Filter files in sidebar**: shows the sidebar, switches `activeSidebarPanel = .explorer`, and sets `focusFileSearch` to focus the sidebar filter field (placeholder `Filter files (⌘ ⌥ F)`). `SidebarView` honors the flag in both `.onAppear` (panel just mounted) and `.onChange`, deferring focus a runloop tick.
- **Security (rendered HTML)** — both `MarkdownWebView` and `QuickLookExtension/PreviewViewController` inject a CSP `<meta http-equiv="Content-Security-Policy">` tag into the generated HTML (`connect-src 'none'`, `base-uri 'none'`, no remote scripts). The app allows `img-src https:` (not `http:`); the QuickLook extension is fully offline — `img-src file: data:` only (it keeps the `network.client` entitlement solely so `WKWebView` can launch), so spacebar previews can't leak the user's IP to tracking pixels. Every string interpolated into JavaScript (markdown content, file paths, search queries, anchor ids) goes through `Helpers/JSEscape.swift` — `templateLiteral(_:)` for `` `...` `` contexts in the generated page, `singleQuoted(_:)` for `evaluateJavaScript` string arguments; the file is compiled into both the app and the QuickLook extension. The page CSP's `script-src`/`style-src` allow `'unsafe-inline'` plus **only** `markraw-preview://assets` — the scheme handler's assets host, which serves a fixed allowlist of bundled files (resolved in the pure, unit-tested `PreviewSchemeHandler.resolve(host:…)`; `..`/unknown names denied; `Access-Control-Allow-Origin: *` only on `.woff2` assets, via the pure `allowsCrossOrigin(_:)`, because KaTeX's `@font-face` loads cross-origin — never on the `local` host). Never allow the `local` host (or `markraw-preview:` wholesale) in `script-src`: that would let a document run scripts from the user's folders. Mermaid 11 and KaTeX run without `'unsafe-eval'`; keep it that way (`HTMLRendererTests` asserts it). `CLIInstaller` shell-quotes every path passed into the privileged `do shell script` via `shellQuote()` (single-quote wrap, `'` → `'\''`).
- **Edit mode** cycles preview → edit → split via `ViewMode.next`. `MarkdownEditorView` wraps `NSTextView` and applies regex-based syntax highlighting inline (no separate highlighter class). Text changes are debounced (300ms for binding, 200ms for highlighting). Unsaved state tracked by comparing `content` vs `contentOnDisk`.
- **TOC** is cached in `TabState.tableOfContents` (rebuilt on file load, not computed on every render). In split mode, TOC updates live as you type. Scrolling uses `tabState.scrollToWebView(anchor:)` which calls `evaluateJavaScript` directly on the stored `WKWebView` reference.
- **Settings** are centralized in `SettingsStore` (typed wrapper over `UserDefaults`, injectable for tests): `excludedFolders` (comma-separated string; the single source of truth for which folders to skip — no `.skipsHiddenFiles`), `sortOrder` (name asc/desc, date newest/oldest; applied in `SidebarView.sortedFiles()`), `showAllFiles`, and `editorFontSize`/`previewFontSize`. Settings-bound views still use `@AppStorage` on the same keys, so they stay in sync.
- **Show all files** — `showAllFiles` is toggled from a labeled footer row in the Explorer sidebar (`SidebarView.showAllFilesToggle`) and a **View > Show All Files** command (`⌘⇧.`); both route through `AppState.toggleShowAllFiles()` (sets the pref + rescans). When off, `FileScanner` returns only Markdown files.
- **Font size** — independent `editorFontSize` (default 13, range 9–32) and `previewFontSize` (default 16, range 11–32), settable via Settings → Content sliders or the View-menu zoom commands. `AppState.increase/decrease/resetActiveFontSize()` (clamped) act on the active surface — preview in `.preview`, otherwise the editor — bound to `⌘+`, `⌘-`, `⌘0` in the View menu, with `⌘=` an increase alias (a hidden `BrowserView` shortcut, since a menu item allows only one key equivalent). `MarkdownEditorView` re-applies its base/heading/bold fonts off the size; `MarkdownWebView` injects `font-size` into `.markdown-body` and live-updates via a `setBaseFontSize` JS call (no reload, so scroll is preserved).
- **PDF export** — **File → Export as PDF…** (`⌥⌘P`, disabled with no file open) calls `AppState.exportToPDF()`. It builds the page with the shared `HTMLRenderer` and renders it **off-screen** through the `PDFRenderer` seam (`LiveWebViewPDFRenderer`: loads the HTML into a throwaway `WKWebView` and calls `WKWebView.createPDF`) — *not* by snapshotting the live preview — so the PDF is independent of scroll position, in-file search highlights, and the on-screen theme. Bytes are written via `FileSystemClient.writeData`; errors surface through `DialogService.presentError`. The export theme comes from a shared setting, `ExportTheme` (Settings → Appearance → *Export Theme*, governing both PDF and HTML), persisted as `SettingsStore.exportTheme`: `.matchSelected` follows the active markdown theme, `.fixed(theme)` always uses a specific one (`.auto` is excluded from the fixed options). `AppState.resolvedExportColors()` resolves it via `exportTheme.resolvedColors(markdownTheme:appIsDark:)`. The page is served through the same `PreviewSchemeHandler` as the preview (no temp file). The orchestration is unit-tested with a fake `PDFRenderer`/`DialogService`; `PreviewSchemeRenderTests` drives the real `LiveWebViewPDFRenderer` (WKWebView does run in the hosted test process).
- **HTML export** — **File → Export as HTML…** (disabled with no file open) calls `AppState.exportToHTML()`. It inlines local images as base64 `data:` URIs via `ImageInliner` (so the file is self-contained/portable), then renders the page with `HTMLRenderer.page(..., standalone: true)` and writes the string via `FileSystemClient.write`. Standalone mode differs from the `WKWebView` render in two ways: it omits the link-click message-handler bridge (so links work natively in a browser) and it **pins the theme** — the bundled `github-markdown.css` resolves its colors from `prefers-color-scheme`, which we can't control in a third-party browser, so standalone mode overrides the github CSS color variables (`--bgColor-*`, `--fgColor-*`, `--borderColor-*`) and sets `<meta name="color-scheme">` to the export theme. Rationale: HTML export is the path to **well-paginated printing** — users open it in a browser and print/Save-as-PDF there, letting the browser's print engine handle page breaks (which a single `createPDF` can't, and which we deliberately don't reimplement).
- **Localization** — UI strings live in a single String Catalog `Markraw/Localizable.xcstrings` (source language `en` + 14 translations: `pt-BR`, `pt-PT`, `es`, `fr`, `it`, `de`, `sv`, `nb`, `pl`, `ru`, `uk`, `zh-Hans`, `zh-Hant`, `ja`). Build setting `SWIFT_EMIT_LOC_STRINGS = YES` (in `project.yml`) makes Xcode auto-extract strings into `.stringsdata` at build; the IDE merges those into the catalog. Two rules when adding UI text:
  - **SwiftUI string *literals*** (`Text("…")`, `Button("…")`, `Label`, `.help("…")`) localize automatically — no code change. If a literal is stored in a `String` property before reaching `Text`, it will **not** localize; type such properties `LocalizedStringKey` (see `WelcomeCard`, `SectionHeader`).
  - **AppKit strings and enum `label` properties** bypass `LocalizedStringKey` — wrap them in `String(localized:comment:)` (see `NSAlert` in `MarkrawApp`/`CLIInstaller`/`DialogService`, window titles in `HelpWindow`/`AboutWindow`, and the `label` getters in `Preferences`/`ViewMode`/`SidebarPanel`/`SortOrder`).
  - **Don't translate** brand names (theme names like `Dracula`/`Nord`, the `markraw` command, `Markraw`) or key-symbol strings (`⌘N`, `⇧⌘.`) — these are marked `"shouldTranslate": false` in the catalog. Add a `comment:` describing the UI context so translations stay context-correct.
  - **Plurals/counts** use the catalog's plural variations (e.g. the search-results bar and the unsaved-changes alert vary by count, with full `one/few/many/other` categories for Polish). Validate the catalog with `xcrun xcstringstool compile`.
  - **Language selection** — the app follows the system language by default; `AppLanguage` (Settings → General picker) overrides it by writing the standard `AppleLanguages` key in `UserDefaults` (and clears it for "System Default"). Read at launch, so a change prompts a relaunch. Adding a language = add an `AppLanguage` case (rawValue is the lproj/BCP-47 code) with its endonym, add the translations to the catalog, then a **clean** build (`make clean-build`) so Xcode emits the new `.lproj`.
  - **Translate for the *context*, not word-by-word.** The same English word can need different translations depending on where it appears (a menu command vs. a button vs. a dialog verb vs. a tooltip vs. a section header). Always read the per-string `comment` (every key has one describing its UI role) and choose the rendering a native speaker expects in that exact spot; match Apple's platform glossary per language so the app feels native. Use each language's correct plural categories (e.g. `one/few/many/other` for `pl`/`ru`/`uk`; `other`-only for `zh-Hans`/`zh-Hant`/`ja`) and preserve every format specifier (`%lld`, `%@`, `%#@argN@`). After editing translations, validate with `xcrun xcstringstool compile` before building.
- **Themes** are independent: app theme (`preferredColorScheme`) and markdown theme (CSS colors injected into HTML) can differ.
- **Heading IDs** are generated by a custom `marked.js` renderer in the HTML template (GitHub-style slugs). The TOC parser in Swift (`TOCItem.extract`) uses matching slug logic and skips fenced code blocks.
- **File scanning** — `WorkspaceStore` owns the open folders/standalone files and calls `FileScanner.scanFiles(in:excludedFolders:includeAllFiles:)`, which returns `MarkdownFileItem`s with `modificationDate` for sort-by-date support. The scanner only calls `enumerator.skipDescendants()` for excluded *directories*, not excluded files like `.DS_Store` (doing so would drop sibling folders). It always skips files with the `.markraw-` prefix — the transient preview/PDF-export pages that pre-scheme-handler versions wrote next to documents (and could leave behind after a crash) — even when `showAllFiles` is on. Rescans run **off the main thread**: `WorkspaceStore.rescanAll()`/`rescanFolder(_:)` snapshot their inputs on main, walk the disk in a detached utility-priority task, and publish the results back on main in a single `openFolders` assignment (one `objectWillChange` per rescan); a generation counter drops stale results so overlapping rescans can't land out of order. Both return their `Task` so tests can await completion — production call sites fire-and-forget. The *initial* scan in `addFolder` stays synchronous by design (`openFolder` needs the file list immediately to pick the initial file; it's one-time and user-initiated). The `FileWatcherService` (FSEvents) triggers a debounced rescan; `AppState` also rescans on app re-activation. The watcher covers every open folder **plus the parent directory of each standalone file**, so files opened on their own are watched too.
- **External-change reconciliation** — on each FSEvents signal (and on app re-activation), `AppState.handleExternalFileChange()` rescans the sidebar **and** asks every open tab to reconcile itself against disk via `TabState.checkForExternalChanges()`. A tab with no unsaved edits reloads silently (preview tracks the file live); a tab with unsaved edits whose file also changed on disk sets `hasExternalChange = true`, which surfaces the `ExternalChangeBanner` (in `BrowserView`) over the active tab. **Reload** (`reloadFromDisk()`) discards local edits for the disk version; **Keep My Version** (`keepLocalVersion()`) keeps the edits and adopts the disk content as the new save baseline so the next save overwrites it. Content comparison (not mtime) drives detection, so markraw's own saves don't raise a false conflict (disk then matches the tab's baseline).

## Version & Release

```bash
make version        # Show current version
make bump-minor     # 1.0.0 → 1.1.0 (updates project.yml, regenerates .xcodeproj)
make prepare        # Update CHANGELOG.md from commits, build universal zip + DMG, commit
make release        # Tag, push, create GitHub Release (uses the personal-account gh token; override with GH=gh)
make undo-release   # Undo the last release (delete GitHub release + tag + zip, drop the release commit)
```

Version is defined in `project.yml` under `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` (both targets must match). The `make bump-*` commands update both targets automatically.

`make prepare`/`make release-notes` build the changelog via `scripts/changelog.sh`, which groups commits by Conventional Commit type into **Features / Bug Fixes / Performance**, with everything else (chore/docs/test/refactor/…) under **Internal improvements**.

`make prepare` produces both a version-stamped zip (`Markraw-<version>.zip`) and a styled drag-to-Applications DMG (`Markraw-<version>.dmg`); both are gitignored. The DMG is built by `make dmg` via [`create-dmg`](https://github.com/create-dmg/create-dmg) (`brew install create-dmg`) using the background image at `scripts/dmg-background.png` (regenerate it with `make dmg-background` / `scripts/generate-dmg-background.swift`). `make release` publishes **both** artifacts, takes its GitHub Release notes from the matching `## [<version>]` section of `CHANGELOG.md` (so the release text mirrors the changelog), pushes commits + tag in a single `git push --follow-tags` (so the pre-push hook runs the tests once, not twice), and deletes the local zip + dmg when done.

`make undo-release` reverses the last release: it deletes the GitHub release and tag (`gh release delete --cleanup-tag`), the local tag, and the zip; if `HEAD` is the `chore(release): v<version>` commit it also drops that commit and force-pushes the rewind (otherwise it leaves history untouched).

## GitHub CLI

`make release` defaults to `GH_TOKEN=$(gh auth token --user carlosrberto) gh` — it runs the real `gh` binary with the maintainer's personal-account token, so it authenticates as the right account even in make's non-interactive shell (the maintainer's `gh p` shell function isn't available there). Contributors using the standard CLI can override per-invocation: `make release GH=gh`.

## Commits & branches

Use **Conventional Commits** for both branch names and commit messages, and keep history **linear**.

**No AI attribution.** Do **not** add `Co-Authored-By: Claude…` or "Generated with Claude Code" trailers/footers to commits in this repo. (This overrides any global default to add them.)

**No merge commits — always rebase.** Integrate a branch by rebasing it onto the base, then fast-forwarding (`git merge --ff-only`). `main` stays a straight line; never create a merge commit.

**Branches:** `<type>/<short-description>` in kebab-case (this project has no Jira/issue tracker, so no ticket prefix).
- Types: `feat`, `fix`, `chore`, `refactor`, `docs`, `test`, `perf`.
- Examples: `feat/file-auto-refresh`, `fix/quicklook-raw-text`, `refactor/appstate-decomposition`, `docs/getting-started-quicklook`.

**Commit messages:** `<type>(<scope>): <subject>` — imperative mood, lowercase subject, no trailing period.
- Scope = the area touched: `webview`, `editor`, `sidebar`, `tabs`, `workspace`, `scanner`, `search`, `settings`, `quicklook`, `cli`, `make` (or omit for repo-wide changes).
- Examples:
  - `feat(webview): open local markdown links via the linkClick handler`
  - `fix(scanner): skip excluded files without dropping sibling folders`
  - `refactor(appstate): extract WorkspaceStore for folders and scanning`
  - `chore(make): add ql-clean to remove stale QuickLook extensions`
  - `docs: sync directory structure with the store decomposition`
