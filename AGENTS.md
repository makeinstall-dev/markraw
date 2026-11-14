# AGENTS.md

Project-wide guidance for AI coding agents (Claude Code, Codex, Aider, etc.). Claude Code reads it as `CLAUDE.md` through the symlink at the repo root.

This file says how the code is **now** and the rules to follow. The reasons live in decision records, [`docs/decisions/`](docs/decisions/README.md), linked below as (NNNN). Read the record before changing what it covers.

## Docs rules

- **A significant change comes with a decision record in the same commit**: a security boundary, a platform requirement, a dependency, a persistence format, a cross-cutting pattern. `make decision TITLE="…"` creates it and its index row. An accepted record is never edited; a change of mind is a new record that supersedes it.
- **Plans** (`docs/plans/`) hold designed but unfinished work, each with a `**Status:**` line (`proposed`, `in progress`, `blocked`) and a row in `docs/plans/README.md`. A finished plan is deleted; its decisions move into records.
- `scripts/check-docs.sh` (`make check-docs`, also the first step of `make test`, so of the pre-push hook) checks record numbering, headings, status/date lines, the records index, every plan's Status and README row, and the wording below (`scripts/check-tone.pl`).
- **Writing.** Two audiences:
  - **User docs** (`docs/guide/`, `docs/USER_GUIDE.md`, `README.md`, `samples/README.md`, the website's own text in `website/data/`, `website/content/` and `website/layouts/`) are for anyone who uses a Mac, not only developers. Say what the user does and what they'll see, in the words the app's menus and settings use. Address the reader as "you". Explain a technical term the first time it's needed (Gatekeeper, front matter, a terminal command), or leave it out. Keep developer detail (file names, build settings, how it works inside) out of them; it belongs in the contributor docs.
  - **Contributor docs** (`AGENTS.md`, `CONTRIBUTING.md`, `docs/decisions/`, `docs/plans/`, `website/README.md`) are for developers: name the thing, then say what it does, with the file, function or setting.
  - **Both** leave out: selling words (`seamless`, `powerful`, `robust`, `intuitive`), buzzword verbs (`leverage`, `streamline`, `empower`) and filler (`simply`, `basically`, `easily`); stock phrases (`under the hood`, `out of the box`, `note that`, `it's worth noting`), exclamations and rhetorical questions; slogan headings and punchline openers (a heading names its subject: "Exporting to PDF", not "Export that travels"); "not X, but Y" contrasts; and a closing line that restates the section. Use the standard term rather than an informal one, and spell out shorthand only a reader of the code would follow.
  - `scripts/check-tone.pl` fails `make test` on the word and phrase list, outside code; the rest is the reviewer's. It skips the decision records (never rewritten), `CHANGELOG.md` (built from commit subjects) and the samples other than `samples/README.md` (they reproduce GitHub's example text and must match their screenshots).
- **User-facing docs** go in the matching `docs/guide/*.md` page, not `docs/USER_GUIDE.md` (a short index). When a new kind of content becomes renderable, update `samples/` and `docs/guide/rendering.md` together. Guide pages are the website's source ([0014](docs/decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)): repo-relative links (a `.md` link with no site page fails `make website`), GitHub-style anchors, no front matter (the `# heading` is the page title, the first paragraph its description), a dollar sign in prose written `\$` (the site renders `$…$` as math; the build fails on a bare `$` outside code, `CHANGELOG.md` included), and raw HTML reviewed like code (the site ships it as is). A new guide page or sample also goes in `website/data/docs.toml` or `website/data/gallery.toml`.
- Keep this file describing the current state; put the "why" in a record and link it.

## Build & Run

Run `make help` to list every target:

```bash
# Setup & build
make setup          # First time: install xcodegen + create-dmg (Homebrew) + git hooks + generate .xcodeproj
make hooks          # Install git hooks only (sets core.hooksPath to .githooks; see Commits & branches)
make generate       # Regenerate .xcodeproj after editing project.yml or adding/removing .swift files
make build          # Build debug (scripts/build.sh: errors, warnings, result, app path; full log in build/build-debug.log; VERBOSE=1 for xcodebuild's output)
make build-release  # Build universal (arm64 + x86_64) release (same report; build/build-release.log)
make clean          # Quit this checkout's running build, unregister every Markraw build but installed copies (/Applications, ~/Applications, a mounted DMG; scripts/unregister-builds.sh), wipe this checkout's DerivedData
make clean-build    # clean + build (fixes stale caches)
make test           # check-docs, then the unit tests (scripts/test.sh: one line per test class, failures, total; full log in build/test.log; VERBOSE=1 for xcodebuild's output)
make check-docs     # Decision records + plans checks only
make screenshots    # Regenerate docs/screenshots from the app (UI tests; isolated bundle id; never part of `make test`)
make screenshots-clean  # Unregister Screenshots builds (a killed run, or one Xcode built)
make ui-test TESTS=ThemeSwitchUITests  # Run one MarkrawScreenshots class that isn't a docs shot (attachments in build/screenshots/attachments)

# Run
make open           # Open the project in Xcode (then Cmd+R)
make run            # Build + launch from the terminal (logs visible in terminal)
make run-bg         # Build + launch non-blocking

# Docs, icon, vendored libraries
make decision TITLE="…"  # Next decision record + index row
make icon              # Regenerate the app icon from scripts/generate-icon.swift
make icon-cache-clear  # Force macOS to refresh the cached icon (needs sudo)
make vendor            # Re-download pinned Mermaid + KaTeX (sha256-checked)

# Website (website/; needs hugo + Tailwind's standalone tailwindcss; never part of `make test`)
make website           # Build into website/public (SITE_URL=… where it's served)
make website-serve     # Serve at localhost:1414, rebuilt on change (SITE_PORT=…)
make website-check     # Build failing on any warning; skipped without the tools

# Version & release (see "Version & Release")
make version / bump-patch / bump-minor / bump-major
make dist / dmg / install / release-notes / prepare / release / undo-release

# Troubleshooting
make ql-reset       # Reset the QuickLook daemon (spacebar preview not refreshing)
make ql-clean       # Unregister old builds and their QuickLook extensions (no build deleted), reset QuickLook
```

Or `make open` and Cmd+R with the **Markraw** scheme (not QuickLookExtension). `make` uses only `$(HOME)`-relative and standard macOS paths. `make release` runs `$(GH)`, plain `gh` by default; a gitignored `Makefile.local` (included if present; see `Makefile.local.example`) holds machine-specific settings, such as `GH` set to another account's token, since make's shell doesn't load shell functions or aliases.

## Project Generation

The Xcode project is generated from `project.yml` by [xcodegen](https://github.com/yonaskolb/XcodeGen). Never edit `.xcodeproj` directly: edit `project.yml` and run `make generate`. Root-level files (Makefile, docs, scripts) must be listed under `fileGroups` in `project.yml` to appear in Xcode.

## Architecture

**Coordinator + stores:** `AppState` is a thin per-window coordinator. It owns injected stores/services (`SettingsStore`, `WorkspaceStore`, `TabStore`, plus the `FileSystemClient`, `DialogService` and `FileWatcherService` seams) and re-publishes their `objectWillChange` so SwiftUI views (observing `AppState` via `@EnvironmentObject`) refresh. Side effects (file IO, AppKit dialogs, FSEvents) live behind protocols, so the logic is unit-testable with fakes.

**Multi-window** ([0001](docs/decisions/0001-one-appstate-per-window-only-favorites-shared.md)): each window owns its own `AppState` (`@StateObject` in `WindowRootView`). Only `FavoritesStore` is shared (injected into every window's `AppState`); `SettingsStore`/`@AppStorage` are UserDefaults-backed so they agree everywhere. `WindowManager.shared` tracks every window's state and the active (key) one: menu commands (`MarkrawCommands`, via `@FocusedObject`, published per window with `.focusedSceneObject`) act on the focused window and are disabled when none is; the `AppDelegate` routes file opens (front window, new tab; queued if no window exists yet), ⌘W (active tab of the key window) and the unsaved-quit guard (across all windows). New Window is ⇧⌘N (⌘N stays New File). Opening a file *externally* (Finder/`open -a`/CLI) spawns a new window: stock SwiftUI `WindowGroup` behavior for an app that handles `.md`.

**Rendering pipeline:** open `.md` → `AppState` opens a `TabState` (via `TabStore`) → `TabState` reads the file (through `FileSystemClient`) → `MarkdownWebView` builds the page with `HTMLRenderer` (`marked.js` GFM + `highlight.js` + GitHub CSS) → served to `WKWebView` from memory by `PreviewSchemeHandler` on the `markraw-preview:` scheme; nothing is written to disk ([0003](docs/decisions/0003-previews-are-served-from-memory-never-written-to-disk.md)). All rendering happens in JavaScript in the web view.

**Diagrams & math** ([0005](docs/decisions/0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md), [0007](docs/decisions/0007-inline-math-follows-github-s-dollar-rules.md), [0008](docs/decisions/0008-macos-13-3-is-the-minimum.md)):
- `Resources/markraw-render.js` (inlined by the app page, loaded with `<script src>` by QuickLook) adds GitHub's syntax to marked as placeholders (`.math`, `pre.mermaid`): `$…$` / `` $`…`$ `` inline math (and `$$…$$` mid-line, display style), `$$…$$` and ` ```math ` blocks, ` ```mermaid ` diagrams. After each render `MarkrawRender.render(root)` loads **KaTeX 0.16 / Mermaid 11** only if the document uses them, from `markraw-preview://assets/…` (app) or the bundle's `vendor/` (QuickLook).
- `Resources/vendor/` is regenerated by `make vendor` (`scripts/vendor-libs.sh`: pinned, sha256-checked, `VERSIONS` + `LICENSES`); never edit it by hand.
- Inline `$` rules: opening `$` not followed by whitespace; closing `$` not preceded by whitespace nor followed by a digit; `\$` literal. A `$$` block can't span a blank line, and `TOCItem.mathBlockEnd` mirrors that so headings inside math stay out of the TOC.
- Rendered Mermaid SVGs are cached by source and swapped in synchronously (split-mode typing re-renders only changed diagrams; one being edited keeps its previous drawing, dimmed, until the new one is ready). Mermaid runs with `securityLevel: 'strict'`; its theme (`dark`/`default`) is fixed per page load, so theme changes reload the page.
- When a render (incl. KaTeX fonts, `font-display:block`) finishes, it sets `body[data-render-state="done"]`. `LiveWebViewPDFRenderer` polls that (50ms, 5s timeout). In-file search and scroll-to-text wait for it too: every search, clear and next/prev goes through `callAsyncJavaScript` → the page's `requestSearch(q)` / `requestSearchNavigation(d)`, which record the request synchronously, `await renderDone()` (bounded by a 5s `Promise.race`) and return `null` if a newer request arrived (Swift ignores `null`), so a clear can't be overtaken by a stale search.
- Search skips `.katex-mathml`, diagram SVGs and unrendered placeholders, so preview and editor counts agree for words in formulas; math that fails to render gets `.math-failed` and stays searchable.
- If `markraw-render.js` is missing, the page and QuickLook guard on `window.MarkrawRender` and render plainly instead of blanking.
- HTML export inlines only what a document uses (`StandaloneLibraries`: Swift-side detection that's a superset of the JS rules, fence languages case-insensitive, KaTeX fonts → `data:` URIs, `scriptSafe` escaping `</script` and `<!--`). After a `make vendor` upgrade, `HTMLRendererTests.testInlinedLibrariesCannotCloseTheirElements` and `MermaidMathRenderTests.testStandaloneExportRendersWithoutAssetsHost` catch inlined code that breaks the page, e.g. a `<!--` that lands inside a `/u` regex (where `<\!--` is a SyntaxError).
- **Minimum is macOS 13.3** (Mermaid's ES2022 class static blocks): `project.yml` sets `MACOSX_DEPLOYMENT_TARGET: "13.3"` in every target, `MarkrawScreenshots` included ([0008](docs/decisions/0008-macos-13-3-is-the-minimum.md) names three; `MarkrawScreenshots` was added later). Don't lower it in any of them, and don't use JS syntax newer than Safari 16.4's WebKit.

**GitHub alerts:** `markraw-render.js` turns top-level `> [!NOTE]`/`[!TIP]`/`[!IMPORTANT]`/`[!WARNING]`/`[!CAUTION]` blockquotes into GitHub's markup (`div.markdown-alert.markdown-alert-<type>` > `p.markdown-alert-title` with an inline Octicon SVG + English title), styled by `github-markdown.css`. A marked `processAllTokens` hook tags only top-level blockquotes (nested ones stay plain); the `blockquote` renderer strips the marker from the first paragraph and falls back to a plain blockquote if it can't. GitHub's rules: marker alone on the first line, case-insensitive, needs a body; unknown type or trailing text → plain blockquote. The CSS takes alert colors from `prefers-color-scheme`, so `HTMLRenderer` pins them per markdown theme on `.markdown-alert` (preview, PDF, standalone export); QuickLook follows the system appearance. Search counts the title, never the marker, so it agrees with the editor's count over `[!NOTE]`. Tests: `AlertRenderTests`, `QuickLookHTMLTests`.

**Edit pipeline:** Cmd+E → `MarkdownEditorView` (`NSViewRepresentable` wrapping `NSTextView`) shows raw markdown with inline regex-based highlighting (no separate highlighter class) → edits update `AppState.selectedContent` (debounced 300ms; highlighting 200ms) → split mode previews live. Cmd+S saves. Colors come from `EditorSyntaxColors` (light/dark only; the markdown theme doesn't apply): `Coordinator.applyAppearance(isDark:)` sets background, caret, typing attributes, **the body color on the whole text storage** (`applyBaseTextColor`, also after each text load; an attribute change registers no undo) and re-highlights. Highlighting is layout-manager temporary attributes, so without the storage recolor plain text would keep the previous theme's color (`ThemeSwitchTests`).

### Directory Structure

```
Markraw/
├── MarkrawApp.swift                 # App entry: per-window WindowRootView (own AppState), the "restore" WindowGroup, MarkrawCommands (@FocusedObject menu), AppDelegate (open/⌘W/quit)
├── WindowManager.swift              # Registry: windows ↔ AppState, active window, queued file-opens, session save/restore; WindowActivationObserver
├── AppState.swift                   # Per-window coordinator (see Key Files)
├── MainView.swift                   # Always renders BrowserView (welcome content in its detail area when no file is open); hosts Quick Open
├── MarkdownWebView.swift            # WKWebView wrapper: link interception, in-file search (HTML from HTMLRenderer)
├── Preferences.swift                # AppTheme, MarkdownTheme, ExportTheme, ThemeColors
├── SettingsView.swift               # Settings tabs (Appearance, Content, General), excluded-folders chip editor
├── Stores/
│   ├── WorkspaceStore.swift         # Open folders + standalone files + scanning
│   ├── TabStore.swift               # Tabs, active selection, open/close/cycle, per-tab observation
│   └── SessionStore.swift           # Codable SessionSnapshot/WindowSnapshot as JSON in UserDefaults (injectable)
├── Services/
│   ├── DialogService.swift          # Protocol + LiveDialogService (panels/alerts); PanelDirectoryMemory (open vs. save dir)
│   ├── FileWatcherService.swift     # FSEvents wrapper, debounced onChange, deinit-safe
│   ├── FileSearchService.swift      # Async content search across open folders (cancellable Task)
│   ├── PDFRenderer.swift            # Protocol + LiveWebViewPDFRenderer (off-screen WKWebView.createPDF)
│   ├── PreviewSchemeHandler.swift   # `markraw-preview:` — `local` host (page from memory + files inside the readable root), `assets` host (allowlisted vendor files)
│   └── FileScanner.swift            # Scans folders for .md files with modification dates, respects exclusions
├── Helpers/
│   ├── HTMLRenderer.swift           # The rendered-markdown page; shared by preview, PDF and HTML export (standalone mode)
│   ├── PreferencesMigration.swift   # One-time copy of the legacy `Markraw` defaults domain
│   ├── WindowCloseGuard.swift       # Forwarding NSWindowDelegate: asks before a window with unsaved tabs closes (0015)
│   ├── LaunchMode.swift             # UI-test mode (`MARKRAW_UI_TEST`): `LaunchMode.defaults`, scene arguments, UITestScene
│   ├── JSEscape.swift               # Escaping for strings interpolated into JS; shared with QuickLook
│   ├── FrontMatter.swift            # YAML front matter → metadata table (small YAML subset); shared with QuickLook
│   ├── QuickLookHTML.swift          # The QuickLook page (compiled into both targets, so tests can render it)
│   ├── StandaloneLibraries.swift    # HTML export: inlines KaTeX/Mermaid only when used
│   ├── ImageInliner.swift           # Local images → base64 data: URIs for HTML export
│   ├── SearchFolding.swift          # Case + diacritic-insensitive matching helpers
│   ├── FileSystemClient.swift       # Protocol + LiveFileSystem + InMemoryFileSystem (test fake)
│   ├── CLIInstaller.swift           # Installs/uninstalls the `markraw` CLI (privileged via NSAppleScript)
│   ├── DropHandler.swift            # handleFileDrop() + selectionDisabled availability extension
│   ├── WindowAppearance.swift       # AppTheme → NSAppearance; `.themedWindowContent()` + WindowAppearanceSetter for every window
│   └── FuzzyMatch.swift             # Token-based fuzzy matching for Quick Open (exact > prefix > contains)
├── Models/                          # MarkdownFileItem/OpenFolder, TOCItem (headings + slugs matching marked), TabState,
│                                    # SettingsStore, FavoritesStore, FileTreeNode, SidebarPanel, SortOrder, ViewMode,
│                                    # SearchNavigation, AppLanguage, SearchResult
├── Views/                           # BrowserView (layout + toolbar), SidebarView, TabBarView, ActivityBarView, QuickOpenView,
│                                    # GlobalSearchView, FavoritesPanelView, MarkdownEditorView, MarkdownPreviewView,
│                                    # FolderTreeView, FolderReorderView, WelcomeView, TOCView, SearchInFileField,
│                                    # HelpWindow (+ ShortcutsView), AboutWindow
├── Info.plist / Markraw.entitlements
├── Localizable.xcstrings            # All UI strings, en + 14 translations
├── InfoPlist.xcstrings              # Localized Info.plist keys
├── Assets.xcassets/
└── Resources/                       # github-markdown.css, github-highlight(-dark).css, highlight.min.js, marked.min.js,
    │                                # markraw-render.js (math/mermaid/alerts + lazy loader; shared with QuickLook)
    └── vendor/                      # Folder reference; `make vendor` regenerates it — never edit by hand
                                     # (mermaid.min.js, katex/ + fonts, VERSIONS, LICENSES)

MarkrawTests/                        # 370+ tests (`make test` is the source of truth); one file per store/seam/feature.
                                     # TestSupport.swift: isolatedFavorites()/isolatedSettings() throwaway UserDefaults.
                                     # Real-WKWebView suites: SplitSearchRefreshTests, PreviewSchemeRenderTests,
                                     # MermaidMathRenderTests, AlertRenderTests, QuickLookHTMLTests.

QuickLookExtension/                  # PreviewViewController loads QuickLookHTML.page with the bundle's resources as base URL

MarkrawScreenshots/                  # UI tests, one per screenshot (`make screenshots`; own scheme, Screenshots configuration)

docs/
├── USER_GUIDE.md                    # Short index of the guide pages
├── guide/                           # User-facing docs, one page per topic (installation, workspace, editing, search,
│                                    # rendering, export, quicklook, command-line, settings, keyboard-shortcuts,
│                                    # troubleshooting, building-from-source); the website mounts it
├── decisions/                       # Decision records + index (README)
├── plans/                           # Unfinished work, each with a Status
└── screenshots/ + screenshots.md

samples/                             # Feature tour, one kind of content per file (+ assets/); for screenshots and trying
                                     # features, not test fixtures. Update it when a new kind of content becomes renderable
website/                             # Hugo site built from docs/guide, samples, CHANGELOG, screenshots, the icon and the vendored
                                     # KaTeX/Mermaid, all mounted (website/README.md, 0014): hugo.toml (mounts), data/ (docs, gallery,
                                     # home sections), content/ (adapters), layouts/ (+ _markup render hooks), assets/css
scripts/                             # build.sh, test.sh, changelog.sh, vendor-libs.sh, check-docs.sh, screenshots.sh + round-corners.swift, unregister-builds.sh, icon + DMG background generators
```

### Key Files

- `AppState.swift` — per-window coordinator. Owns the stores/services and the shared `FavoritesStore` (`activeFileIsFavorite`/`toggleActiveFavorite`), re-publishes their changes, holds cross-cutting UI state (view mode, alert flags, active sidebar panel) and the unsaved-changes guard. Most methods delegate to the stores; the heavier flows live here: **rename** (favorites reparent, open-tab re-point, unsaved-edit alert) and **delete** (close orphan tabs, drop the favorite, refuse if any tab is dirty), both through the `DialogService`/`FileSystemClient` seams. `sessionSnapshot()` / `restore(from:)` (see Session restore). `previewReadableRoot(for:)` (see `MarkdownWebView`).
- `MainView.swift` — always renders `BrowserView` (activity bar + sidebar + toolbar always present); `WelcomeView` (Open File / Open Folder cards) fills the detail area when no file is open. Hosts Quick Open.
- `BrowserView.swift` — `ActivityBarView` | sidebar (Explorer/Search/Favorites) | `DraggableDivider` | `TabBarView` + detail area (preview/edit/split, unsaved-changes and external-change banners, TOC panel).
- `MarkdownWebView.swift` — each web view's `PreviewSchemeHandler` serves the page at `markraw-preview://local/<abs path of the .md>`, mirroring the file system so relative images/links resolve as with `file:`. Other requests are served from disk only inside the **readable root**, `AppState.previewReadableRoot(for:)`: the outermost open sidebar folder containing the document, else the document's own folder (component-wise prefix after resolving symlinks). Don't widen it beyond folders the user opened ([0004](docs/decisions/0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md)). PDF export uses the same root; HTML export inlines images via `ImageInliner`, which isn't confined. A JS click handler intercepts every link, scrolls in-page anchors itself, and posts other links to the `linkClick` message handler; `routeLinkClick` maps `markraw-preview:` URLs back to `file:` and routes them (local `.md` → app navigation; other local files and web/mail/tel → default app via `NSWorkspace`). `decidePolicyFor` reuses `routeLinkClick` as a fallback. Search runs via JS without reload.
- `TabState.swift` — per-tab `ObservableObject`: `fileURL`, `content`, `contentOnDisk`, `tableOfContents`, weak `WKWebView` reference.

### Sandbox stance

([0002](docs/decisions/0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md)) The main app is **unsandboxed** (`com.apple.security.app-sandbox` false), so not App-Store-distributable as is. The QuickLook extension is sandboxed, read-only on the previewed file, and keeps `com.apple.security.network.client` only because a sandboxed `WKWebView` can't launch without it (removing it made every preview blank); offline-ness is enforced by its CSP. Don't add entitlements to either target without a new decision record.

### Four Targets in `project.yml`

- `Markraw` — main app.
- `QuickLookExtension` — Finder spacebar preview. Its page (`Helpers/QuickLookHTML.swift`, compiled into both targets) is independent of `HTMLRenderer` (`prefers-color-scheme` instead of an explicit theme) but shares `markraw-render.js`. `Markraw/Resources` is a group except `vendor/`, which both targets include as a folder reference. QuickLook only uses the extension when Markraw handles `.md`, so the app declares `LSHandlerRank = Owner` for `net.daringfireball.markdown`; the extension's `QLSupportedContentTypes` lists only `net.daringfireball.markdown` (claiming `public.plain-text` makes macOS skip it and show raw text).
- `MarkrawTests` — unit tests: pure logic, the stores/seams, and `AppState` behavior via in-memory and scripted fakes, plus real-`WKWebView` suites (WKWebView runs in the hosted test process).
- `MarkrawScreenshots` — UI tests that take `docs/screenshots/` (see **UI tests**). Own scheme, built in the `Screenshots` configuration (Debug under `com.carlosroberto.markraw.screenshots[.quicklook|.uitests]`); not in the `Markraw` scheme's test action, so `make test` and the pre-push hook stay unit tests only.

## Key Patterns

- **Concurrency** — `SWIFT_STRICT_CONCURRENCY: targeted` in every target. Every SwiftUI-facing `ObservableObject` is `@MainActor` (`AppState`, `TabStore`, `WorkspaceStore`, `SettingsStore`, `TabState`, `FavoritesStore`, `WindowManager`, `FileSearchService`). Pure helpers stay nonisolated (`FileScanner`, `HTMLRenderer`, `JSEscape`, `FileSystemClient` implementations, `ImageInliner`, `FuzzyMatch`). The only off-main paths are the detached tasks in `WorkspaceStore.rescanAll`/`rescanFolder` and `FileSearchService.search` (engine: `nonisolated static performSearch`). `FileWatcherService` is deliberately **not** `@MainActor` (its deinit-time `stop()` couldn't call an isolated method) but is main-queue by construction (FSEvents on `DispatchQueue.main`, main-run-loop Timer); its `onChange` is `@MainActor () -> Void`, invoked via `MainActor.assumeIsolated`. New stores/services feeding SwiftUI: `@MainActor`, with blocking work in a `Task.detached` over value-type snapshots.
- **Session restore** ([0010](docs/decisions/0010-session-restore-on-by-default-in-a-separate-restore-window-group.md)) — setting `reopenWindowsAtLaunch` (Settings → General, default **on**; off = fresh launch). `SessionStore(defaults:)` keeps a `SessionSnapshot` (one `WindowSnapshot` per window: folders, standalone files, tabs, active tab, view mode, sidebar panel/visibility, as standardized paths; front window last) as JSON under `sessionSnapshot`. Unsaved edits, scroll, search, history and frames aren't saved.
  - Only `WindowManager.shared` gets a `SessionStore`/`SettingsStore`; `WindowManager()` in tests persists nothing, test-built `AppState`s never touch the session, and `shared` has no session when `LaunchMode.persistsSession(environment:)` is false: in the XCTest host (`XCTestConfigurationFilePath`), which shares the real app's defaults domain, and in a UI test (`MARKRAW_UI_TEST`). Every UI test sets `MARKRAW_UI_TEST=1` (see **UI tests**).
  - **Saving:** debounced (1s) on any registered state's `objectWillChange`, window close and key-window change; plus `prepareForTermination()` from `applicationShouldTerminate` once quitting is certain (after the unsaved guard), which then freezes saving. With the setting off, a save clears the snapshot.
  - **Restoring:** the first window to register starts it. A window registering for the **first** time (`AppState.hasRegisteredWindow`; SwiftUI can re-register the launch window's view) during the restore takes the next saved window, then asks for one more via `openWindow`, which opens **`WindowGroup(id: "restore")`** (same `WindowRootView`, `isRestoreWindow: true`, `.handlesExternalEvents(matching: [])`); it registers with `requested: true`. Requests are deferred a tick and counted (`windowsRequested`, never reset). A requested window (`requested: true` while `windowsRequested > 0`) always takes the next saved window, even after the restore ended; if none is left it's surplus and closed (`closeWindowRequested` → `hostWindow?.close()`, dispatched async since it runs in that window's `onAppear`, or on attach). A restore-group window with no request outstanding is an ordinary window.
  - A 5s timeout ends the restore; ending it (timeout, or ⌘Q mid-restore via `prepareForTermination`) keeps unclaimed saved windows in `restoreQueue`, which `currentSnapshot()` saves ahead of the open windows. Missing paths are skipped silently; tabs inside restored folders reuse the scanned sidebar URLs; folders are added via `workspace.addFolder` (synchronous scan on main, so `openFolder`'s initial-file pick never runs, and big repos lengthen launch).
  - Files opened at launch (Finder, `open -a`, `markraw x.md`) are held during the restore, then open in the front (last restored) window.
  - With the setting on, each window gets `isRestorable = false` (via `WindowActivationObserver(onAttach:)`) and `applicationWillFinishLaunching` registers `ApplePersistenceIgnoreState` (registration domain, not persisted). So frames aren't restored (windows reopen cascaded at default size; each `WindowGroup` keeps its own frame autosave), and minimized windows reopen un-minimized. With the setting off, nothing changes.
  - Tests: `SessionRestoreTests`.
- **Tabs** — each open file gets a `TabState`. `TabStore` owns the array and `activeTabID`; `AppState` delegates. `selectedFileURL`, `selectedContent`, `tableOfContents` are `AppState` shims over the active tab. The close-with-unsaved guard and standalone-file cleanup on close stay in `AppState`: every close (tab X, the context menu's Close / Close Others / Close All, ⌘W) goes through `closeTabsWithCheck`, which closes at once unless one of the tabs has unsaved edits (`TabState.hasUnsavedChanges`, whatever tab is active and whatever the view mode). Then nothing closes until one prompt for the whole batch is answered, as the quit guard does: Save and Close / Discard / Cancel act on `pendingCloseTabs`, never on the active tab, and a tab whose save fails stays open. Closing a window (its close button, File > Close) asks the same way for its unsaved tabs and closes once they're saved or discarded: `WindowCloseGuard` wraps SwiftUI's window delegate, installed from `WindowActivationObserver(onAttach:)`, and calls `AppState.windowShouldClose(isTerminating:closeWindow:)`, which never asks while quitting or for a surplus restore window ([0015](docs/decisions/0015-a-forwarding-window-delegate-asks-before-a-window-with-unsaved-tabs-closes.md)).
- **Injectable seams** — `AppState(fileSystem:dialogs:pdfRenderer:settings:favorites:workspace:)` defaults to live implementations. Tests use `InMemoryFileSystem`, a scripted `FakeDialogService` and isolated `UserDefaults` suites: no disk, no modal dialogs.
- **Sidebar selection** uses a custom `Binding` (in `SidebarView`), not `onChange`: a click on a file opens it in a tab (`AppState.selectFile`); folder rows and a cleared selection are ignored. Opening a file never discards edits, since each file has its own tab.
- **Activity bar + sidebar panels** — `SidebarPanel` (explorer/search/favorites) picks the sidebar view; clicking the active panel's icon toggles the sidebar. Layout: `ActivityBarView` (44px) | sidebar (200–400px, `DraggableDivider`) | detail.
- **File tree** — `FileTreeNode.buildTree()` from flat `[MarkdownFileItem]`, rendered with recursive `DisclosureGroup` (not `OutlineGroup`) so folder labels toggle at every level. Reordering is for root folders only (Move Up/Down, or the `FolderReorderView` sheet, since macOS `List` can't reorder hierarchical rows in place).
- **Preferences domain** ([0009](docs/decisions/0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md)) — `UserDefaults.standard` is **`com.carlosroberto.markraw`**. Keep `CFBundleIdentifier`/`CFBundleExecutable`/`CFBundleName`/`CFBundlePackageType` in `Markraw/Info.plist` (build-setting references; `GENERATE_INFOPLIST_FILE` is off). `PreferencesMigration.runAtLaunch()`, at the start of `MarkrawApp.init` right after `LaunchMode.refuseUnsafeLaunch()` (before any store or `@AppStorage` read), copies every key of the legacy `Markraw` domain once (flag `migratedLegacyPreferencesDomain`); legacy wins conflicts and is left in place; skipped in the XCTest host and in a UI test. A migrated `AppleLanguages` may apply only from the second launch. The test host runs inside the real domain: every test-built `AppState` passes `settings: isolatedSettings()` and `favorites: isolatedFavorites()`, and no test reads or writes `UserDefaults.standard` (`runAtLaunch` takes its domains as parameters). A full `make test` leaves the real domain byte-identical (AppKit may still save the test host's window frame there).
- **UI tests** ([0013](docs/decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md)) — every UI test launches with `MARKRAW_UI_TEST=1`, in a build whose bundle id isn't `com.carlosroberto.markraw` (the `Screenshots` configuration). Both are enforced: `LaunchMode.refuseUnsafeLaunch()` (first line of `MarkrawApp.init`) exits when UI-test mode meets the real bundle id, and `ScreenshotTests.setUpWithError` fails unless the test bundle is `com.carlosroberto.markraw.screenshots.uitests`. `LaunchMode` (`Helpers/LaunchMode.swift`) reads the variable once; in that mode:
  - **Defaults:** the app uses the suite `com.carlosroberto.markraw.uitest`, emptied at launch. Read and write preferences through `LaunchMode.defaults` (`.standard` outside UI-test mode), never `UserDefaults.standard` or `UserDefaults()`: the stores' default arguments use it, and `.defaultAppStorage(LaunchMode.defaults)` on each window's content and the Settings scene covers `@AppStorage` (a view in an `NSHostingView` outside the scenes, like Help/About, needs its own). `LaunchModeTests` fails on a new `.standard`/`UserDefaults()`.
  - No session, no preferences migration, `isRestorable = false` and `ApplePersistenceIgnoreState` registered.
  - **Scene arguments** (ignored outside UI-test mode): `-MarkrawSceneFolder`/`-MarkrawSceneFile` (absolute paths; the folder is added without the initial-file pick), `-MarkrawSceneViewMode`, `-MarkrawSceneAppTheme`, `-MarkrawSceneMarkdownTheme` (raw values), `-MarkrawSceneWindowSize 1280x800` (first window's content, centered), `-MarkrawSceneSidebarPanel`, `-MarkrawSceneTOC YES|NO`; plus `-AppleLanguages (en)`. Themes and the TOC flag are written into the suite; `UITestScene` applies the rest to the first window, then clears its first responder (no caret in shots).
  - **Render done:** the preview page posts `body[data-render-state]` changes to the `renderState` message handler (always on; no handler = no-op). In UI-test mode `MarkdownPreviewView` exposes it as the value of the invisible accessibility element `preview-render-state` (`loading`/`pending`/`done`), which tests wait on. It's an AppKit view (`RenderStateAccessibilityView`) because SwiftUI's `.accessibilityValue` on a plain element isn't visible to XCUITest. `RenderStateRelayTests` covers the page side.
  - `make screenshots` → `scripts/screenshots.sh`: `build-for-testing` into `build/screenshots/` (own DerivedData, gitignored), **checks the built app's `CFBundleIdentifier` before running anything**, `test-without-building`, `xcresulttool export attachments`, copies each expected shot (the script's `SHOTS` list; a missing one fails) to `docs/screenshots/<name>.png` via `sips`, then makes the area outside the window's rounded corners transparent (`scripts/round-corners.swift`: a window screenshot is its rectangle of the screen, desktop included; continuous corners, macOS 26's radii in points, the main window 26 and Settings 13, times the pixels per point; the edge is cut 1 point in, where the window's antialiased border blends with the desktop). An exit trap unregisters the built app, runner and QuickLook extension (the build registers them with Launch Services) and deletes the UI-test suite and the screenshot app's own defaults domain `com.carlosroberto.markraw.screenshots` (AppKit saves its window frames there; never the real `com.carlosroberto.markraw`); after a killed run, `make screenshots-clean` does it (the screenshot app claims `.md`). It also unregisters Screenshots-configuration apps in Xcode's DerivedData (default location, plus a custom absolute one set in Xcode), which running the `MarkrawScreenshots` scheme from Xcode leaves registered. Adding a shot = a test in `MarkrawScreenshots/ScreenshotTests.swift` + its name in `SHOTS`. The script runs only `ScreenshotTests`; other classes in the target (`ThemeSwitchUITests`: theme switches in Settings and the editor, with screenshot attachments and a luminance check of the Settings theme cards) run with `make ui-test TESTS=<class>` (`UI_TESTS=<class>`: same build, id check and cleanup, attachments left in `build/screenshots/attachments`, `docs/` untouched). UI tests need macOS Automation Mode: on a Mac that requires authentication for it, the runner asks for Touch ID/password when it starts.
- **Favorites** — `FavoritesStore` (injectable `UserDefaults`): string array under `favoritePaths`, standardized absolute paths (`standardizedFileURL.path`) everywhere; a legacy comma-joined value is migrated on first read. Toggle via a file row's or tab's context menu, or `⌘D` (File menu, label flips Add/Remove). Shown **only** in the Favorites panel (star icon), even when the folder isn't open (bare path).
- **Quick Open** (`Cmd+P`) — `fuzzyMatch()`: query split into tokens, all must match (case-insensitive), scored exact > prefix > contains.
- **Global search** — `FileSearchService.performSearch(query:files:)` is a pure, synchronous engine (matches with `range(of:options:.caseInsensitive)` on the original line so ranges survive Unicode case folds); `search(...)` runs it in a detached task and returns the `Task`. 300ms debounce in the view; `cancel()` stops it and clears results.
- **Search folding** — matching is case- **and** diacritic-insensitive everywhere ("volatil" ↔ "volátil"). Swift: `searchFoldingOptions`/`searchContains`/`searchFolded` (`Helpers/SearchFolding.swift`; in-file editor search, global search, sidebar filter, Quick Open). Preview JS: `foldWithMap` in `HTMLRenderer` (NFD + strip combining marks + lowercase, with a folded→original index map). Keep the two in agreement so split-mode counts match.
- **Search shortcuts** (all `CommandGroup` buttons in `MarkrawApp.swift`; each field's placeholder shows its shortcut):
  - `⌘F` **Find in file** — focuses `SearchInFileField` (`appState.focusInFileSearch`) in every view mode. Highlights all matches in the active surface (web view in preview/split, `NSTextView` in edit/split), scrolls to the first, shows `x / N`. Enter / ⇧Enter / the chevrons go next/prev via a `SearchNavigation` value (direction + monotonic token) held in `BrowserView` and forwarded to `MarkdownWebView` (JS `nextMatch()`/`prevMatch()`) and `MarkdownEditorView` (coordinator `searchMatches: [NSRange]` + `activeMatchIndex`; active orange, others yellow). Both report back through `onMatchUpdate`. The editor re-highlights only when query or text changes (`searchMatchesStale`), not on every `updateNSView`, which would reset `activeMatchIndex`.
  - **Live edits keep search current:** the web view's fast path (same file, new content → `renderMarkdown` via JS, no navigation, so no `didFinish`) re-runs the query itself (`Coordinator.applyLiveEdit` → `searchAfterRerender` → `refreshSearch` → `requestSearch(q, true)`): the active index is kept, clamped, nothing scrolls; a query changed in the same update is a fresh search. The editor's `NSTextView` is reused across tabs, so it preserves only for the same query **and** document (`Coordinator.updateSearch(query:document:textChanged:)` / `preservesActiveMatch`, document = `documentURL` from `BrowserView`): typing and reload-from-disk preserve; a tab switch starts at the first match and scrolls. Preserving by index moves the highlight when a new match is typed above it, on both surfaces (accepted). `renderMarkdown` keeps the scroll position.
  - `⌘⇧F` **Find in all files** — shows the sidebar, `activeSidebarPanel = .search`, sets `focusGlobalSearch`.
  - `⌘⌥F` **Filter files** — shows the sidebar, `activeSidebarPanel = .explorer`, sets `focusFileSearch`; `SidebarView` honors it in `.onAppear` and `.onChange`, deferring focus a runloop tick.
- **Security (rendered HTML)** ([0006](docs/decisions/0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md)) — both pages carry a CSP `<meta>` (`connect-src 'none'`, `base-uri 'none'`, no remote scripts). App: `img-src` allows `https:` (never `http:`); `script-src`/`style-src` are `'unsafe-inline'` plus **only** `markraw-preview://assets`. Never allow the `local` host (or `markraw-preview:` wholesale) there, and never `'unsafe-eval'` (`HTMLRendererTests` asserts it). The assets host serves a fixed allowlist resolved in the pure `PreviewSchemeHandler.resolve(host:…)` (`..`/unknown names denied); `Access-Control-Allow-Origin: *` only on `.woff2` (`allowsCrossOrigin(_:)`), never on `local`. QuickLook is fully offline: `img-src file: data:` only. Every string interpolated into JS goes through `JSEscape` (`templateLiteral(_:)` for the generated page, `singleQuoted(_:)` for `evaluateJavaScript` arguments). `CLIInstaller` shell-quotes every path in its privileged `do shell script` via `shellQuote()`.
- **Edit mode** cycles preview → edit → split (`ViewMode.next`). Unsaved = `content != contentOnDisk`.
- **TOC** — cached in `TabState.tableOfContents` (rebuilt on load, live in split mode). Scrolling: `tabState.scrollToWebView(anchor:)`. Heading IDs come from a custom marked renderer (GitHub-style slugs); `TOCItem.extract` uses the same slug logic and skips fenced code.
- **Settings** — `SettingsStore` (typed, injectable): `excludedFolders` (comma-separated; the only exclusion source — no `.skipsHiddenFiles`), `sortOrder` (applied in `SidebarView.sortedFiles()`), `showAllFiles`, `editorFontSize`, `previewFontSize`, `exportTheme`, `reopenWindowsAtLaunch`, plus read-only `appTheme`/`markdownTheme`/`contentMaxWidth`/`imageMaxWidth`. Settings views use `@AppStorage` on the same keys.
- **Show all files** — sidebar footer toggle and **View > Show All Files** (`⌘⇧.`), both via `AppState.toggleShowAllFiles()` (sets + rescans). Off = only Markdown files.
- **Font size** — `editorFontSize` (13, 9–32) and `previewFontSize` (16, 11–32): Settings → Content sliders or `AppState.increase/decrease/resetActiveFontSize()` (clamped; preview in `.preview`, else editor) on `⌘+`/`⌘-`/`⌘0`; `⌘=` is a hidden `BrowserView` alias (a menu item takes one key equivalent). The editor re-applies its fonts; the web view live-updates via `setBaseFontSize` (no reload, scroll kept).
- **PDF export** (**File → Export as PDF…**, `⌥⌘P`, disabled with no file open; `AppState.exportToPDF()`) — renders the shared `HTMLRenderer` page **off-screen** through the `PDFRenderer` seam (`LiveWebViewPDFRenderer`: throwaway `WKWebView` + `createPDF`, served by `PreviewSchemeHandler`), not a snapshot of the live preview, so scroll, highlights and on-screen theme don't leak in. Writes via `FileSystemClient.writeData`; errors via `DialogService.presentError`. Theme: `ExportTheme` (Settings → Appearance → *Export Theme*, shared with HTML export; `.matchSelected` or `.fixed(theme)`, never `.auto`), resolved by `AppState.resolvedExportColors()`.
- **HTML export** (**File → Export as HTML…**, disabled with no file open; `AppState.exportToHTML()`) — `ImageInliner` → `HTMLRenderer.page(..., standalone: true)` → `FileSystemClient.write`. Standalone mode omits the link-click bridge and **pins the theme** (overrides `--bgColor-*`/`--fgColor-*`/`--borderColor-*` and sets `<meta name="color-scheme">`), since a browser's `prefers-color-scheme` can't be controlled. HTML export is the path to well-paginated printing (browser print engine); don't reimplement page breaks in PDF export.
- **Localization** — one String Catalog, `Markraw/Localizable.xcstrings` (`en` + `pt-BR`, `pt-PT`, `es`, `fr`, `it`, `de`, `sv`, `nb`, `pl`, `ru`, `uk`, `zh-Hans`, `zh-Hant`, `ja`). `SWIFT_EMIT_LOC_STRINGS = YES` extracts strings into `.stringsdata` at build time and the Xcode IDE merges them into the catalog, so command-line builds (`make build`) don't add new keys to `Localizable.xcstrings`: add them in Xcode or by hand.
  - SwiftUI string **literals** localize automatically. A literal stored in a `String` before reaching `Text` doesn't: type it `LocalizedStringKey` (see `WelcomeCard`, `SectionHeader`).
  - AppKit strings and enum `label`s: `String(localized:comment:)`.
  - Every new string gets a `comment:` describing its UI context (menu command, button, dialog, tooltip…). Translators read it: translate for that spot, using Apple's platform glossary per language.
  - Don't translate brand names (theme names, `markraw`, `Markraw`) or key symbols; they're `"shouldTranslate": false`.
  - Plurals use the catalog's variations with each language's categories (`one/few/many/other` for `pl`/`ru`/`uk`; `other` only for `zh-Hans`/`zh-Hant`/`ja`); preserve every format specifier (`%lld`, `%@`, `%#@argN@`). With a plural substitution plus plain arguments (`%@`, `%lld`), reference the plain ones **positionally** (`%#@arg1@: %2$@`, never `%@`; several `%#@argN@` are fine) and add a test that formats it in every `.lproj`, like `UnsavedChangesAlertTests` ([0011](docs/decisions/0011-plural-strings-with-extra-arguments-use-positional-specifiers.md)). Validate with `xcrun xcstringstool compile`.
  - **Language override:** `AppLanguage` (Settings → General) writes `AppleLanguages` (cleared for "System Default"), read at launch, so a change prompts a relaunch. Adding a language: an `AppLanguage` case (rawValue = lproj/BCP-47 code, endonym label), the translations, then `make clean-build` so the new `.lproj` is emitted.
- **Themes** — app theme and markdown theme (CSS colors in the page) are independent. Every window applies the app theme with `.themedWindowContent()` (`Helpers/WindowAppearance.swift`; main windows, Settings, Help, About): it sets the window's `NSAppearance` synchronously (`WindowAppearanceSetter`), requests an explicit color scheme (never `.preferredColorScheme(nil)`, which doesn't undo an earlier explicit one), and keys the content's identity on theme + system appearance (`AppTheme.contentIdentity`), so a switch rebuilds it and no view keeps a color resolved under the old appearance. State that must survive a switch lives above the modifier (Settings' selected tab in `SettingsView`). Help and About, hosted outside the scenes, get `.defaultAppStorage(LaunchMode.defaults)`.
- **File scanning** — `FileScanner.scanFiles(in:excludedFolders:includeAllFiles:)` returns `MarkdownFileItem`s with `modificationDate`. Call `enumerator.skipDescendants()` only for excluded *directories* (doing it for a file like `.DS_Store` drops sibling folders). Always skip `.markraw-` files (leftovers of older versions), even with `showAllFiles`. Rescans run off main: `rescanAll()`/`rescanFolder(_:)` snapshot inputs on main, walk in a detached utility task, publish in one `openFolders` assignment; a generation counter drops stale results; both return their `Task` for tests. The initial scan in `addFolder` stays synchronous (`openFolder` needs the list to pick the initial file). `FileWatcherService` triggers a debounced rescan and watches every open folder **plus each standalone file's parent directory**; `AppState` also rescans on app re-activation.
- **External changes** — on each FSEvents signal and re-activation, `AppState.handleExternalFileChange()` rescans and calls `TabState.checkForExternalChanges()` on every tab. No unsaved edits → silent reload. Unsaved edits and the file changed on disk → `hasExternalChange = true` → `ExternalChangeBanner`: **Reload** (`reloadFromDisk()`) or **Keep My Version** (`keepLocalVersion()`, adopts disk as the new baseline). Detection compares content, not mtime, so Markraw's own saves don't raise a conflict.

## Version & Release

```bash
make version        # Show current version
make bump-minor     # 1.0.0 → 1.1.0 (updates project.yml, regenerates .xcodeproj)
make prepare        # Update CHANGELOG.md from commits, build universal zip + DMG, commit
make release        # Tag, push, create GitHub Release
make undo-release   # Delete the GitHub release + tag + zip; drop the release commit if it's HEAD
```

- Version: `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` (both targets must match; `make bump-*` updates both).
- `scripts/changelog.sh` groups commits by Conventional Commit type into **Features / Bug Fixes / Performance**, everything else under **Internal improvements**.
- `make prepare` builds `Markraw-<version>.zip` and a drag-to-Applications `Markraw-<version>.dmg` (both gitignored; DMG via `create-dmg` with `scripts/dmg-background.png`, regenerated by `make dmg-background`).
- `make release` publishes both, takes notes from the matching `## [<version>]` section of `CHANGELOG.md`, pushes commits + tag in one `git push --follow-tags` (tests run once in the pre-push hook; if the push fails, the local tag is deleted so it can run again), and deletes the local zip + dmg.
- `make undo-release` deletes the GitHub release and tag (`gh release delete --cleanup-tag`), the local tag and zip; if `HEAD` is `chore(release): v<version>` it drops that commit and force-pushes the rewind.

## Commits & branches

Use **Conventional Commits** for branch names and commit messages, and keep history **linear**.

- **No AI attribution.** No `Co-Authored-By: Claude…` or "Generated with Claude Code" trailers/footers in this repo (overrides any global default).
- **No merge commits — always rebase**, then `git merge --ff-only`.
- **Branches:** `<type>/<short-description>` in kebab-case (no ticket prefix). Types: `feat`, `fix`, `chore`, `refactor`, `docs`, `test`, `perf`. E.g. `feat/file-auto-refresh`, `fix/quicklook-raw-text`.
- **Messages:** `<type>(<scope>): <subject>`, imperative, lowercase, no trailing period. Scopes: `webview`, `editor`, `sidebar`, `tabs`, `workspace`, `scanner`, `search`, `settings`, `quicklook`, `cli`, `make` (or none for repo-wide). E.g. `fix(scanner): skip excluded files without dropping sibling folders`.
- **Hooks** (`.githooks/`, installed by `make hooks`; `core.hooksPath` stays the relative `.githooks`, so each worktree runs its own copy):
  - `commit-msg` rejects a subject that isn't `<type>(<scope>): <subject>` (types `feat`, `fix`, `perf`, `refactor`, `chore`, `docs`, `test`, `style`, `build`, `ci`, `revert`; lowercase scope), one that starts with a capital or ends with a period, and AI-attribution lines. `fixup!`/`squash!`/`amend!` and `git revert`'s `Revert "…"` subjects pass; prose that mentions CLAUDE.md does too (only whole attribution lines are rejected).
  - `pre-push` checks only commits the remote doesn't have: none (a deletion, a tag on a pushed commit) → nothing; only Markdown, `docs/`, `website/` or `samples/` → `make check-docs`; anything else → `make test`. When the guide, samples, changelog, screenshots, website or a file the website mounts changed, it also runs `make website-check`. The checks run on the working tree, so it stops unless the pushed commit is `HEAD` and tracked files have no uncommitted changes.
