# 0010. Session restore: on by default, in a separate restore window group

- Status: accepted
- Date: 2026-11-10

## Context

Users reopen the same folders and documents every day. macOS window
restoration brings windows back but not Markraw's state (folders, tabs,
view mode), and SwiftUI can't tell a window Markraw asked for from one
macOS opened on its own (for example, the window of a file that launched
the app). Windows are independent workspaces
([0001](0001-one-appstate-per-window-only-favorites-shared.md)).

## Decision

- Settings → General → *Reopen windows and documents at launch*
  (`reopenWindowsAtLaunch`), **on by default**. Off launches fresh, as
  before.
- `SessionStore` keeps a Codable snapshot per window (folders, standalone
  files, tabs, active tab, view mode, sidebar panel and visibility) as
  JSON in `UserDefaults`. **Unsaved edits aren't saved**, nor scroll
  positions, search, history or window frames.
- `WindowManager` saves it debounced and once more when quitting is
  certain (after the unsaved-changes guard), then stops saving, so the
  windows closing during quit can't save an empty session.
- Windows Markraw asks for open from a separate
  **`WindowGroup(id: "restore")`** that never receives file opens. That's
  the only way to tell them from windows macOS opens: windows registering
  for the first time take the next saved window, and a requested window
  with nothing left to restore is closed instead of shown blank (this
  happens when a window macOS opened, such as the document window of a
  Finder launch, claimed the last saved window).
- Missing paths are skipped silently. Saved windows nobody claimed (a
  5-second timeout, or quitting mid-restore) stay in the session.
- A file that launches the app opens in the front restored window once
  the restore is done.
- With the setting on, macOS window restoration is off for Markraw
  (`isRestorable = false`, `ApplePersistenceIgnoreState` in the
  registration domain), so nothing reopens twice.
- The session is never saved or restored in the XCTest host.

## Alternatives

- **Off by default**: most users would never find it.
- **Save unsaved edits too**: a second copy of the document to reconcile
  with disk; quitting already asks about unsaved changes.
- **Rely on macOS window restoration**: no folders or tabs, and it can't
  be combined with Markraw's restore without windows opening twice.
- **Skip the restore when a file launches the app**: the next save would
  overwrite the saved session with just that file.

## Consequences

- Windows reopen cascaded at the default size, since `isRestorable = false`
  also turns off frame restoration. The two window groups remember
  different sizes.
- Folders are scanned synchronously on restore, so big repositories make
  launch slower.
- A future XCUITest target launches the app without
  `XCTestConfigurationFilePath`, so it needs its own guard to keep the
  session out of the real defaults.
- Checked in real launches of a copy with an isolated bundle id: N saved
  windows reopen as N windows, with and without
  `-NSQuitAlwaysKeepsWindows YES`; launching by a file with 3 saved
  windows gives 3 windows, the file in the front one, no blank window
  (3 runs). With macOS's saved state for 6 windows, the setting on
  launches 1 window and off restores the 6: AppKit neither reads nor
  rewrites that state while the setting is on, so turning it off later
  brings back whatever macOS last saved. Minimizing doesn't fire
  `onDisappear` (macOS 26, Xcode 26), so a minimized window stays in the
  session and reopens un-minimized.
