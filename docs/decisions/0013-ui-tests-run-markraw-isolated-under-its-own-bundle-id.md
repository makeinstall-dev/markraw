# 0013. UI tests run Markraw isolated, under its own bundle id

- Status: accepted
- Date: 2026-11-11

## Context

`make screenshots` drives the real app with XCUITest, and later UI tests
will too. Since 1.10 the app's bundle id is `com.carlosroberto.markraw`
([0009](0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md)),
so a UI test that launches a normal build writes into the user's real
preferences, saved session
([0010](0010-session-restore-on-by-default-in-a-separate-restore-window-group.md))
and macOS window state. That already happened once with a hand-launched
test copy. A UI test launches the app as a separate process, without
`XCTestConfigurationFilePath`, so the unit-test host's guards don't apply.

Two kinds of writes need stopping. Markraw's own (settings, favorites, the
session, the preferences migration, panel directories) go wherever the
code points them. AppKit's (window frames, saved application state,
Launch Services and pluginkit registration) always go to the bundle id's
domain, whatever the code does.

## Decision

Two layers, both required.

**1. UI-test mode in the app.** Every UI test launches with
`MARKRAW_UI_TEST=1`. `LaunchMode` (`Helpers/LaunchMode.swift`, nonisolated,
environment as a parameter) reads it once. In that mode:

- The app's defaults are the suite `com.carlosroberto.markraw.uitest`,
  emptied at launch (`removePersistentDomain`). The name is fixed, not
  random, so runs don't pile up plist files. Everything that used
  `UserDefaults.standard` uses `LaunchMode.defaults` instead (`.standard`
  outside UI-test mode): the stores' default arguments (`SettingsStore`,
  `FavoritesStore`, `SessionStore`, `LiveDialogService`'s panel memory,
  `AppLanguage`), `@AppStorage` through `.defaultAppStorage` on each
  window's content and the Settings scene, the Help/About theme reads and
  the TOC toggle command. `LaunchModeTests` scans the app sources and fails
  on any new `.standard` outside three allowed lines: the switch itself,
  the argument-domain read, and AppKit's `ApplePersistenceIgnoreState`
  registration (registration domain, never persisted), plus the
  migration's target, which returns early in this mode. We picked a unit
  test over a grep in `check-docs.sh` because it sits next to the other
  isolation tests.
- No session: `WindowManager.shared` gets no `SessionStore` when
  `LaunchMode.persistsSession(environment:)` is false (the unit-test host
  or a UI test). `PreferencesMigration.runAtLaunch()` returns early.
  Windows get `isRestorable = false` and `ApplePersistenceIgnoreState` is
  registered, whatever the session setting says.
- **Scene arguments** set up what a test needs. They're read from the
  argument domain (never persisted) and **ignored outside UI-test mode**,
  so a stray argument can't change a user's app:
  `-MarkrawSceneFolder <abs path>`, `-MarkrawSceneFile <abs path>`,
  `-MarkrawSceneViewMode preview|edit|split`,
  `-MarkrawSceneAppTheme light|dark`,
  `-MarkrawSceneMarkdownTheme <raw value>`,
  `-MarkrawSceneWindowSize <w>x<h>` (points, content size of the first
  window, then centered), `-MarkrawSceneSidebarPanel
  explorer|search|favorites`, `-MarkrawSceneTOC YES|NO`, plus the standard
  `-AppleLanguages (en)`. Themes and the TOC flag are written into the
  suite, so `@AppStorage` and `SettingsStore` read them from one place. A
  folder is added without `openFolder`'s initial-file pick (as session
  restore does), so a scene with a folder and a file shows one tab.
- **Render-done signal.** XCUITest can't read the DOM. The preview page
  relays `body[data-render-state]` to a `renderState` message handler (a
  `MutationObserver`; no handler means no-op, as in PDF export or a
  browser). That relay is always on and cheap. In UI-test mode only, the
  preview publishes the state as the value of an invisible accessibility
  element, `preview-render-state` (`loading`, `pending`, `done`), which
  the test waits on. Outside UI-test mode the element doesn't exist, so
  VoiceOver users never meet it. The element is a 1-point AppKit view
  (static-text role, `accessibilityValue()` overridden), not a SwiftUI
  `.accessibilityValue`: the first run found the SwiftUI element with
  no value at all, so the test timed out although the page had
  rendered. `RenderStateRelayTests` checks the page side in a real
  `WKWebView`.
- **Stable shots.** The scene sets the window to 1280 × 800 points and
  then clears the first responder, so no blinking caret ends up in a
  shot (the sidebar filter takes focus at launch). Each shot waits two
  seconds after the render (overlay scrollbars fade).

**2. A separate bundle id.** The `Screenshots` build configuration
(Debug-based) sets `com.carlosroberto.markraw.screenshots` for the app,
`….screenshots.quicklook` for the extension (it must stay prefixed by the
app's id) and `….screenshots.uitests` for the UI test bundle. A command-line
`PRODUCT_BUNDLE_IDENTIFIER=` override would give every target the same id,
so it can't work. `scripts/screenshots.sh` builds for testing, **checks the
built app's `CFBundleIdentifier` before running anything**, then runs
`test-without-building`. The build itself registers the app with Launch
Services (Xcode's `RegisterWithLaunchServices` step), so the script
unregisters the app, the runner (`lsregister -u`) and the extension
(`pluginkit -r`) on exit, success or failure. That's why the steps live in
a script with an exit trap rather than in the Makefile recipe. Everything
is built in `build/screenshots/` (gitignored, its own DerivedData).

**Both layers are enforced outside `make screenshots` too.** The scheme's
test action uses the `Screenshots` configuration, but nothing stops
`xcodebuild -configuration Debug test` or an edited scheme in Xcode, and
that would launch the real `com.carlosroberto.markraw` with
`MARKRAW_UI_TEST=1`. So:

- The app refuses: `LaunchMode.refuseUnsafeLaunch()`, the first line of
  `MarkrawApp.init` (before any window or store), exits with a message
  when UI-test mode meets the real bundle id. The decision is the pure
  `LaunchMode.refusalReason(bundleIdentifier:environment:)`, unit-tested.
  The unit-test host runs under the real id without the variable, so it's
  unaffected.
- The tests refuse: `ScreenshotTests.setUpWithError` fails unless the
  test bundle is `com.carlosroberto.markraw.screenshots.uitests`.

**Cleanup.** The script's exit trap also deletes the UI-test suite. A run
killed with SIGKILL skips the trap and leaves the screenshot app
registered, and that app claims `.md` (`LSHandlerRank = Owner`), so
`make screenshots-clean` unregisters every app (and its extensions) under
`build/screenshots/` and deletes the suite.

The rule for any future UI test: launch with `MARKRAW_UI_TEST=1`, in a
build whose bundle id isn't `com.carlosroberto.markraw`.

## Alternatives

- **One layer only.** The bundle id alone leaves Markraw's own
  `.standard` reads and writes in place. They'd go to the screenshot
  domain, which a previous run could have dirtied, so runs wouldn't be
  reproducible. UI-test mode alone can't redirect AppKit's writes to the
  real domain or its saved state.
- **A random suite name per run.** It's isolated too, but leaves a plist
  behind on every run.
- **Reading the themes straight from the argument domain.** The app
  would then read a theme from two places (the scene and the suite);
  writing the scene into the suite keeps one.
- **A `screencapture` script, or fastlane.** A `screencapture` script is
  fragile and needs Screen Recording for the terminal; fastlane adds Ruby
  for App Store features Markraw doesn't use.

## Consequences

- `make test` stays unit tests only: the `MarkrawScreenshots` target has
  its own scheme and isn't in the `Markraw` scheme's test action.
- Running UI tests needs macOS Automation Mode. On a Mac where enabling it
  requires authentication, the test runner asks for it (Touch ID or
  password) when it starts. Whether to allow it without authentication
  (`automationmodetool`) is the machine owner's call.
- A new direct `UserDefaults.standard` or `UserDefaults()` use fails
  `LaunchModeTests`; use `LaunchMode.defaults`. A view hosted outside the
  scenes (`NSHostingView` in the Help/About windows) that uses
  `@AppStorage` needs its own `.defaultAppStorage(LaunchMode.defaults)`.
- Two runs give the same document pixels. The window's rounded corners,
  its 1-point edge and the translucent title bar and sidebar divider
  show whatever is behind the window, so those pixels differ between
  runs. The first comparison (19 shots) found 170 to 900 differing
  pixels per shot, all there; 57,000 in one dark shot whose title bar
  had a different window behind it; and 2,900 in `split-light`, where
  the editor's glyph antialiasing also differed (no visible change at
  4× zoom). Shots are taken at the
  display's scale: 1× (1280 × 800 pixels) on the maintainer's display.
- `make ql-clean` also matches extensions registered from
  `build/screenshots/`, in case a run was killed before its cleanup.
