# 0001. One AppState per window; only favorites are shared

- Status: accepted
- Date: 2026-06-25

## Context

Markraw started as a single window with one `AppState`. Supporting
several windows meant choosing what a second window is: another view of
the same workspace, or a workspace of its own (for example, one per
repository, each with its own folders and tabs). SwiftUI's menu
commands, the `AppDelegate` (file opens, ⌘W, the unsaved-changes guard
on quit) and every view assumed there was one state.

## Decision

Each window is an independent workspace. `WindowRootView`, inside the
`WindowGroup`, creates its own `AppState` as a `@StateObject`: its own
folders, standalone files, tabs, selection and view mode.

- Only `FavoritesStore` is shared: one instance is injected into every
  window's `AppState`. `SettingsStore` and `@AppStorage` read
  `UserDefaults`, so settings are the same in every window without being
  shared objects.
- `WindowManager.shared` is an app-level registry of the windows' states
  and of the active (key) window. It queues file opens that arrive before
  any window exists.
- Menu commands (`MarkrawCommands`) act on the focused window through
  `@FocusedObject`, and are disabled when no window is focused.
- The `AppDelegate` routes opened files to the front window (a new tab),
  runs ⌘W against the key window, and aggregates the unsaved-changes guard
  across all windows when quitting.
- New Window is ⇧⌘N; ⌘N stays New File.

## Alternatives

- **One shared `AppState`, several views of it**: two windows would show
  the same tabs and selection, which isn't what a second window is for.
- **Share the workspace, keep tabs per window**: folders opened in one
  window would appear in every other, so a window per repository wouldn't
  work.

## Consequences

- Anything app-wide (menu commands, the quit guard, file opens) has to go
  through `WindowManager`, not a single global state.
- Opening a file from outside the app (Finder, `open -a`, the `markraw`
  command) can spawn a new window: that's SwiftUI's `WindowGroup`
  behavior for an app that declares it handles `.md`, not something
  Markraw chooses.
- Session restore
  ([0010](0010-session-restore-on-by-default-in-a-separate-restore-window-group.md))
  builds on this registry.
