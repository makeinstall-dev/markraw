# Changelog

All notable changes to this project will be documented in this file.

## [1.10.0] - 2026-11-10

### Features

- **workspace:** reopen the last session's windows and documents at launch
- **webview:** render github alert blockquotes
- **quicklook:** render mermaid diagrams and math
- **webview:** render mermaid diagrams and math
- **webview:** serve bundled libraries from the assets host

### Bug Fixes

- **app:** stop the unsaved-changes quit alert from crashing
- **webview:** keep the preview scroll position on live re-render
- **webview:** refresh in-file search after a live re-render
- **app:** set the bundle identifier and migrate preferences

### Internal improvements

- note positional arguments for plural strings with extra args
- keep the suite off the real preferences domain
- document session restore
- note live search refresh and scroll keeping in split mode
- note the preferences domain and its migration
- keep AppStateBehaviorTests off the real preferences
- **webview:** cover alert link-definition fallback and raw html bodies
- document github alerts
- sync agent notes with mermaid/math review fixes and the 13.3 minimum
- **make:** add run-bg and hooks to .PHONY
- require macOS 13.3 for the bundled mermaid
- document mermaid and math rendering
- **make:** vendor mermaid and katex


## [1.9.1] - 2026-11-04

### Bug Fixes

- **webview:** load parent-relative images within the open folder


## [1.9.0] - 2026-10-27

### Features

- **webview:** render yaml front matter as a metadata table


## [1.8.3] - 2026-10-15

### Bug Fixes

- **webview:** serve the preview from memory instead of temp files


## [1.8.2] - 2026-10-14

### Bug Fixes

- **quicklook:** restore network.client so WKWebView can launch


## [1.8.1] - 2026-08-21

### Bug Fixes

- **window:** pin the titlebar separator so the sidebar stops blending in
- **changelog:** escape at-mentions in generated release notes


## [1.8.0] - 2026-08-19

### Features

- **search:** match ignoring diacritics across every search surface

### Bug Fixes

- **search:** in-file search no longer dies on a match at the start of a text node
- **search:** valid Unicode match ranges and deterministic tests
- **quicklook:** render previews fully offline; block plaintext-http images app-wide
- **webview:** replace private drawsBackground KVC with public API
- **webview:** unique temp preview pages with full cleanup
- **webview:** escape every string interpolated into JavaScript
- **appstate:** stop leaking the didBecomeActive observer

### Performance

- **workspace:** move folder rescans off the main thread

### Internal improvements

- sync guides with the hardening changes; document sandbox stance
- **concurrency:** adopt `@MainActor` and targeted strict checking
- **favorites:** store paths as a string array with legacy migration
- remove dead code and hoist editor syntax regexes


## [1.7.0] - 2026-08-04

### Features

- **search:** unify in-file search across preview and edit with next/prev navigation


## [1.6.0] - 2026-07-30

### Features

- **sidebar:** permanently delete files and folders from the file tree
- **sidebar:** rename files and folders from the file tree context menu

### Bug Fixes

- **webview:** match GitHub slug algorithm so TOC and anchor links resolve

### Internal improvements

- sync guides and shortcuts with the removed back/forward/refresh
- **i18n:** remove orphaned Back/Forward/Refresh string-catalog keys
- **tab:** drop the back/forward/navigation test cases
- remove unused toolbar back/forward/refresh + dead per-tab navigation
- sync user guide, contributing, and readme with current code
- rename CLAUDE.md to AGENTS.md and symlink the original path
- **dialogs:** unify rename/delete on the NSAlert-based seam
- document root folder reordering in README and user guide


## [1.5.0] - 2026-07-18

### Features

- **sidebar:** reorder root folders via context menu and reorder sheet

### Bug Fixes

- **sidebar:** honor current sort order when picking the initial file


## [1.4.1] - 2026-07-14

### Bug Fixes

- fix issue with theme switching not propagating correctly


## [1.4.0] - 2026-07-08

### Features

- **search:** scroll to the matched line when a search result is clicked

### Internal improvements

- sync README, guides, and CLAUDE.md with current code


## [1.3.0] - 2026-06-29

### Features

- **theme:** match macOS dark mode and add popular themes
- **window:** support multiple independent windows
- **i18n:** add Japanese (ja) translation
- **dialogs:** remember last open and save directories separately
- **export:** add self-contained Export as HTML
- **export:** add a separate PDF export theme setting
- **export:** add Export as PDF for the active document

### Bug Fixes

- **export:** pin export web view appearance to the theme

### Internal improvements

- **export:** rename PDFExportTheme to ExportTheme
- docs,i18n: localize PDF export strings and sync CLAUDE.md
- **webview:** extract shared HTMLRenderer from MarkdownWebView


## [1.2.0] - 2026-06-23

### Features

- localize the UI and ship 14 languages
- font-size controls, zoom shortcuts, and Help/sidebar discoverability

### Internal improvements

- document font-size and show-all features, rename guide title
- **help:** group keyboard shortcuts into a two-column layout
- move user guide to docs/USER_GUIDE.md and link screenshots


## [1.1.0] - 2026-06-23

### Features

- **webview:** reconcile open tabs when files change on disk
- **make:** add a styled drag-to-Applications DMG to the release flow

### Bug Fixes

- **make:** stop changelog.sh exiting 1 and dropping sections

### Internal improvements

- add more app screenshots and docs/screenshots.md
- update screenshot
- update .gitignore
- explain the Gatekeeper first-launch block (Privacy & Security / xattr)


## [1.0.0] - 2026-06-22

### Features

- **about:** show copyright and GPLv3 license in the About window
- **ui:** always show workspace chrome instead of a separate welcome screen
- **favorites:** panel-only favorites with tab menu, ⌘D, full-row hit target
- **shortcuts:** show key symbols and fix find/filter focus
- **search:** add working focus shortcuts + placeholder hints for all three search fields
- **make:** group changelog by conventional commit type
- add show-all-files toggle and VS Code-style Quick Open
- add real-time file watching; fix sort, unsaved state, sidebar animation
- add tooltips to interactive controls
- remove recents, improve TOC/sidebar/welcome UX
- add 8 themes; fix TOC navigation; improve sidebar
- improve save UI with unsaved dot and tab indicator
- add tabs, editor, search, favorites, activity bar, tests
- redesign welcome screen, organize settings into tabs
- prefer README when opening a folder
- add TOC sidebar, help menu, fullscreen shortcut
- add about screen, subfolder counts, search shortcuts; fix CLI
- add navigation, search, link handling, CLI tool, sidebar improvements
- add settings, themes, tree sidebar, drag-and-drop
- initial macOS Markdown viewer app

### Bug Fixes

- **webview:** reload on file switch so images render after changing tabs
- point GitHub repo and issue links at the markraw-app repository
- **make:** launch the freshly-built app, not a stale DerivedData build
- address branch-review follow-ups
- **security:** add CSP to rendered HTML and shell-escape CLI installer paths
- make Markraw the owner handler for .md so QuickLook works by default
- don't claim public.plain-text in the QuickLook extension
- open local non-markdown links and consolidate link routing
- don't drop a folder's files when a sibling has an excluded file
- open local markdown links when clicked
- command palette filtering, duplicates, toolbar layout
- anchor link scrolling and JS click interceptor
- editor typing attributes inheriting heading/bold styles
- command palette filtering, duplicates, make run
- command palette filtering, duplicates, make run
- tab bar click handling and Cmd+W closing tabs first
- command palette background, tab switching/closing, undo menu
- tabs, favorites, menus, search, editor, UI consistency
- local image rendering and folder refresh
- anchor links via heading IDs and smooth scroll

### Performance

- optimize tab switching with JS content update

### Internal improvements

- add an always-latest download link to the README
- **make:** improve the release flow
- **make:** make `make release` use the personal gh account non-interactively
- update README screenshot to current Markraw UI
- add SPDX GPL-3.0-or-later headers to source files
- license under GPLv3
- sync with favorites, shortcuts, cold-start, and hook changes
- run tests on pre-push via a tracked git hook
- sync with current app state
- document commit and branch conventions
- sync documentation with the AppState decomposition
- cover closeTab standalone-cleanup branch
- slim AppState to a coordinator + split MarkrawApp
- extract FileWatcherService for FSEvents
- extract TabStore for tab lifecycle
- extract WorkspaceStore for folders/standalone files + scanning
- extract SettingsStore for typed, injectable settings
- move AppKit modals behind a DialogService seam
- introduce FileSystemClient seam for file IO
- add AppState characterization tests (refactor safety net)
- remove unused SessionStore
- default 'make release' to 'gh p'
- fix stale per-line match expectation in FileSearchService
- sync documentation with current code
- make Makefile portable for all contributors
- add make ql-clean to remove stale QuickLook extensions
- rename app to Markraw with new icon
- add make run-bg for non-blocking launch
- fix content size
- move clean-install testing to its own section
- move clean-install testing guide to CONTRIBUTING
- add CLAUDE.md
- add clean-install testing guide to GETTING_STARTED
- add screenshot, fix placeholder URLs, update license and build config
- add Makefile, icon, changelog, release workflow
- add new documentation

