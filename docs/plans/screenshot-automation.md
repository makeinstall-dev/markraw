# Plan: screenshot automation

`make screenshots` regenerates `docs/screenshots/` from the running app, so the README, the guide and the website ([website.md](website.md)) never show an old version of Markraw. This is task D of the [roadmap](roadmap-to-public-release.md).

**Status:** blocked: the first UI test run needs Automation Mode authentication on the maintainer's Mac. Steps 1–4 are on `feat/screenshot-automation` ([0013](../decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md)); the one-shot run stopped at the runner's authentication request (`Authentication canceled. System authentication is running.`), before the app was launched.

## What's already decided

From the roadmap, not to be reopened:

- **No `screencapture` script** (fragile, needs Screen Recording for the terminal) and **no fastlane** (adds Ruby for App Store features Markraw doesn't use).
- A **screenshot mode in the app**, switched on by an environment variable: a throwaway UserDefaults suite, no session saved or restored, no preferences migration. **Launch arguments set the scene** (folder, file, view mode, app and Markdown theme, window size, `-AppleLanguages (en)`).
- A **UI test target**, one test per shot, each waiting for the preview's `body[data-render-state="done"]` before `app.windows.firstMatch.screenshot()`.
- **`make screenshots`** runs the target, exports the attachments with `xcrun xcresulttool export attachments`, optimizes them with `sips` and copies them into `docs/screenshots/`.
- **Two steps:** one shot first (the preview of `samples/basics.md`, light) to prove the permission prompts and the export, then the full set. Shots use the documents in `samples/`.

Choices this plan makes that the roadmap left open are marked **Decision for the worker**. Take them unless the code shows they don't work. If one doesn't, record what you did instead in the decision record (step 1).

## Why isolation matters here

A UI test launches the real app. Since 1.10 its bundle id is `com.carlosroberto.markraw`, so a careless run writes into the maintainer's real preferences, saved session and macOS window state. That has happened once already, with a hand-launched test copy. Two layers prevent it:

1. **A separate bundle id for screenshot builds** (step 2). AppKit's own writes (window frames, saved application state, Launch Services) go to a domain nobody uses.
2. **UI-test mode in the app** (step 1). Markraw's own reads and writes go to a throwaway suite, and the session code stays off.

Either layer alone leaves a gap. The bundle id doesn't stop the app's own `UserDefaults.standard` reads, and UI-test mode can't redirect AppKit's writes.

## Steps

### 1. UI-test mode in the app

- [ ] **The contract.** **Decision for the worker:** name the variable `MARKRAW_UI_TEST=1`, not "screenshot mode": every UI test target, present or future, launches with it, whatever it tests. Read it once in a small nonisolated helper (e.g. `Helpers/LaunchMode.swift`) that takes the environment as a parameter, so it's unit-testable.
- [ ] **Throwaway defaults.** In UI-test mode the app uses `UserDefaults(suiteName: "com.carlosroberto.markraw.uitest")`, emptied at launch (`removePersistentDomain(forName:)`). **Decision for the worker:** use a fixed name wiped each run, not a random one, so runs don't pile up plist files. Inject it everywhere `.standard` is used today:
  - `SettingsStore(defaults:)`, `FavoritesStore(defaults:)` (in `MarkrawApp`) and the `AppState` that `WindowRootView` creates;
  - `@AppStorage`, through `.defaultAppStorage(suite)` on the `WindowGroup` contents and the `Settings` scene (`SettingsView`, `MainView`, `MarkdownPreviewView`, `MarkdownEditorView`, `BrowserView` use it);
  - the direct `UserDefaults.standard` uses: the theme reads in `HelpWindow` and `AboutWindow`, and the TOC toggle command in `MarkrawApp.swift`, which flips `showTOC` on `.standard`. Leave the `ApplePersistenceIgnoreState` registration on `.standard`: it's AppKit's key, in the registration domain, and isn't persisted. `rg 'UserDefaults\.standard|@AppStorage' Markraw` lists them all; a unit test or a grep in `check-docs.sh` can keep new ones from slipping in. Your call which.
- [ ] **No session, no migration.** `WindowManager.shared` builds without a `SessionStore` when `MARKRAW_UI_TEST` is set, the same branch as the XCTest host (`XCTestConfigurationFilePath`). Move that test into a pure function such as `LaunchMode.persistsSession(environment:)` and unit-test it. `PreferencesMigration.runAtLaunch()` returns early. Windows get `isRestorable = false` whatever the setting says.
- [ ] **This closes the XCUITest caveat** in `AGENTS.md` (Session restore): a UI test launches the app without `XCTestConfigurationFilePath`, but always with `MARKRAW_UI_TEST`, so neither the session nor the preferences are touched. Replace the caveat with the rule ("every UI test sets `MARKRAW_UI_TEST=1`").
- [ ] **Scene arguments**, read from the argument domain (`UserDefaults.standard` sees `-key value` launch arguments without persisting them) and **ignored unless `MARKRAW_UI_TEST` is set**, so a stray argument can't change a user's app. **Decision for the worker**, the names:

  | Argument | Effect |
  |---|---|
  | `-MarkrawSceneFolder <abs path>` | `openFolder` in the first window |
  | `-MarkrawSceneFile <abs path>` | `openFile` (a tab), after the folder |
  | `-MarkrawSceneViewMode preview\|edit\|split` | `AppState.viewMode` |
  | `-MarkrawSceneAppTheme light\|dark` | written to the suite as `appTheme` |
  | `-MarkrawSceneMarkdownTheme <raw value>` | written as `markdownTheme` (e.g. `github-light`, `github-dark`) |
  | `-MarkrawSceneWindowSize 1280x800` | content size of the first window, set in `onAttach`, then centered |
  | `-MarkrawSceneSidebarPanel explorer\|search\|favorites` | `activeSidebarPanel` |
  | `-MarkrawSceneTOC YES\|NO` | written as `showTOC` (the TOC panel; `@AppStorage` in `BrowserView`) |
  | `-AppleLanguages (en)` | standard; read by Foundation |

  Writing themes into the suite, rather than relying on the argument domain reaching a suite, keeps `@AppStorage` and `SettingsStore` reading one place. If a state a shot needs (the sidebar panel, for instance) is view-local `@State`, lift it into `AppState` or set it from the test with its keyboard shortcut. Don't add a third way.
- [ ] **Render-done signal for the test.** XCUITest can't read the DOM. **Decision for the worker:** where `markraw-render.js` sets `body[data-render-state="done"]`, also post a `renderState` message, if the page has that handler. `MarkdownWebView`'s coordinator relays it to an accessibility element (e.g. identifier `preview-render-state`, value `done`) that the test waits on with an `XCTNSPredicateExpectation`. Keep it cheap and always on, or only in UI-test mode; either is fine, but say which in the record. `QuickLookHTMLTests` and `MermaidMathRenderTests` must still pass.
- [ ] **Decision record** in the same commit (`make decision TITLE="UI tests run Markraw isolated, under its own bundle id"`): the variable, the suite, the scene arguments, the separate bundle id, and why both layers. That contract is what later UI tests rely on.
- [ ] **Unit tests:** parsing the scene arguments (pure), `persistsSession(environment:)`, and that a `SettingsStore`/`FavoritesStore` on the suite never touches `.standard`.

### 2. A separate bundle id for screenshot builds

- [ ] **Decision for the worker:** add a `Screenshots` build configuration in `project.yml` (based on Debug) that sets `PRODUCT_BUNDLE_IDENTIFIER` per target: `com.carlosroberto.markraw.screenshots` for the app, `com.carlosroberto.markraw.screenshots.quicklook` for the extension (it must stay prefixed by the app's id) and `com.carlosroberto.markraw.screenshots.uitests` for the UI test bundle. A plain `xcodebuild PRODUCT_BUNDLE_IDENTIFIER=…` override would give every target the same id, so it can't work.
- [ ] `make screenshots` **checks the built app's id before running anything** (`/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier'` on the built `Info.plist`) and stops on a mismatch. Build and test are separate steps for this reason (`build-for-testing`, check, `test-without-building`).
- [ ] **Clean up after the run:** unregister the built app (`lsregister -u`) and its QuickLook extension (`pluginkit -r`). Otherwise Finder may pick the screenshot build's extension for `.md` spacebar previews. `make ql-clean` only looks for `com.carlosroberto.*.quicklook` under DerivedData; check whether it matches this build, or add the path.

### 3. The UI test target

- [ ] `MarkrawScreenshots` in `project.yml`: `type: bundle.ui-testing`, `TEST_TARGET_NAME: Markraw`, sources in `MarkrawScreenshots/`, and its own scheme `MarkrawScreenshots`. **It must not join the `Markraw` scheme's test action**: `make test` (and the pre-push hook) stays unit tests only.
- [ ] One test per shot. Each one sets `launchEnvironment["MARKRAW_UI_TEST"] = "1"` and the scene arguments, launches, waits for `preview-render-state` = `done` (where there's a preview; 10s timeout, then fail), then attaches `app.windows.firstMatch.screenshot()` as an `XCTAttachment` named after the shot (`lifetime = .keepAlways`). It ends with `app.terminate()`.
- [ ] Find the samples from the test's own file: `URL(fileURLWithPath: #filePath)` → repo root → `samples/`. No hard-coded home paths.
- [ ] Settings: open it with `app.typeKey(",", modifierFlags: .command)`, pick the tab, and screenshot that window.
- [ ] Hide what changes between runs: the editor's blinking caret (put the cursor at the start and accept a caret; or resign first responder) and overlay scrollbars caught mid-fade. Folder order is by name (the default sort) in a fresh suite.

### 4. `make screenshots`

- [ ] **Decision for the worker:** everything goes to a gitignored `build/screenshots/` (its own `-derivedDataPath`), so it never touches the developer's normal DerivedData and is easy to clean up. Outline:

  ```make
  SCREENSHOTS_ID = com.carlosroberto.markraw.screenshots
  screenshots: ## Regenerate docs/screenshots from the app (UI tests, isolated bundle id)
  	xcodebuild -project $(PROJECT) -scheme MarkrawScreenshots -configuration Screenshots \
  	  -derivedDataPath build/screenshots/dd build-for-testing
  	# check the built app's CFBundleIdentifier is $(SCREENSHOTS_ID), else stop
  	xcodebuild … test-without-building -resultBundlePath build/screenshots/run.xcresult
  	xcrun xcresulttool export attachments --path build/screenshots/run.xcresult \
  	  --output-path build/screenshots/out
  	scripts/screenshots.sh build/screenshots/out docs/screenshots
  	# lsregister -u / pluginkit -r the built app and extension
  ```

- [ ] `scripts/screenshots.sh` reads the export's `manifest.json` with `jq` (attachments are exported under generated file names; the manifest maps them back to the attachment names), then copies each to `docs/screenshots/<name>.png`. **Decision for the worker** on `sips`: keep the 2× (Retina) pixels, convert to PNG, and resample only images wider than 2560 px (`sips --resampleWidth 2560`). No new dependencies; if a PNG optimizer is wanted later, it's optional, like the website's tools. Run `shellcheck` on it.
- [ ] Fail if any expected shot is missing from the manifest, so a skipped test can't leave a stale image.

### 5. First one shot, then the full set

**First commit:** steps 1–4 with **one** shot, `preview-basics-light` (`samples/` open, `basics.md`, preview, light). Record in the PR or the commit which permission prompts appeared and what approving them took:

- **Automation Mode:** `automationmodetool` on the maintainer's Mac says *"Automation Mode is disabled. This device requires user authentication to enable Automation Mode."* So the first UI test run will ask for a password. Only the maintainer can approve it. Whether to run `sudo automationmodetool enable-automationmode-without-authentication` is their call; don't do it for them.
- **Screen Recording / Accessibility:** may or may not be asked for. Write down what was.

**Then the full set.** **Decision for the worker:** names are `<scene>-<light|dark>.png`; window 1280×800 points; Markdown theme `github-light` / `github-dark`; app theme matching. The website's gallery ([website.md](website.md)) uses the `sample-*` names, so keep them stable.

| Shot | Scene |
|---|---|
| `welcome-light`, `welcome-dark` | no file open |
| `preview-basics-light`, `preview-basics-dark` | `samples/`, `basics.md`, preview |
| `edit-light`, `edit-dark` | `basics.md`, edit |
| `split-light`, `split-dark` | `basics.md`, split |
| `toc-light` | `long-document.md`, preview, TOC panel open |
| `sample-<name>-light` for `code`, `tables`, `images`, `diagrams`, `math`, `alerts`, `front-matter` | that sample, preview |
| `sample-diagrams-dark`, `sample-math-dark` | dark variants of the two that change most |
| `settings-appearance-light` | Settings → Appearance |

`sample-basics-light` is `preview-basics-light`. The gallery reuses it instead of a copy.

- [ ] Replace the old images: `sample.png` → `preview-basics-light`, `start_view` → `welcome-light`, `edit_view` → `edit-light`, `split_view` → `split-light`, `toc_sidebar` → `toc-light`, `settings` → `settings-appearance-light`, and the `_dark` ones likewise. Delete the old files.
- [ ] Update every link: `docs/screenshots.md` (rewritten from the table above), the README hero (`toc_sidebar.png` today), and any `docs/guide/` page (`rg 'screenshots/' README.md docs`).

### 6. Docs

- [ ] `AGENTS.md`: `make screenshots` under Build & Run, the `MarkrawScreenshots/` target in the directory map and under the targets ("Four targets"), the Session restore caveat replaced by the UI-test rule, and the record linked.
- [ ] `docs/guide/building-from-source.md`: how to run `make screenshots` and the one-time Automation Mode prompt.
- [ ] Delete this plan, and its row in [README.md](README.md), in the commit that finishes the full set. The record keeps the decisions.

## Checks before it's integrated

- [ ] The maintainer's real preferences are untouched by a full run: compare `defaults export com.carlosroberto.markraw - | shasum` before and after, and check that `~/Library/Saved Application State/com.carlosroberto.markraw.savedState` didn't change.
- [ ] No QuickLook extension from the screenshot build stays registered: `pluginkit -mvA | rg screenshots` is empty after the run.
- [ ] `make test` runs the unit tests only, and still passes.
- [ ] Running `make screenshots` twice gives the same images, or say what differs (font smoothing, timing).
- [ ] Only claim GUI behavior you watched happen; list the rest as unverified.

## Conflicts to expect

`feat/auto-updates` (task F) also edits `project.yml`, `Makefile`, `MarkrawApp.swift` and `SettingsView.swift`. Whichever lands second rebases. For `project.yml`, resolve by hand, then `make generate` (never merge `project.pbxproj` by hand).

## Open questions

- Should the gallery have dark shots for every sample? This plan takes two; adding more is a row in the table.
- Localized screenshots (`-AppleLanguages (de)` etc.) would be cheap with this setup, but nothing uses them yet.
