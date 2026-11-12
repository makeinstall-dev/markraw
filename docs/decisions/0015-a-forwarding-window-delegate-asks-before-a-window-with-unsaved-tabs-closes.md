# 0015. A forwarding window delegate asks before a window with unsaved tabs closes

- Status: accepted
- Date: 2026-11-12

## Context

Closing a tab with unsaved edits asks first (Save and Close, Discard,
Cancel), and so does quitting. Closing a whole window didn't: its close
button, or File > Close, closed it and dropped the edits of every unsaved
tab in it.

AppKit asks a window's delegate before a user-initiated close:
`performClose(_:)` (the close button and the Close menu item) calls
`windowShouldClose(_:)`, and a `false` keeps the window open.
`NSWindow.close()` never asks. But every Markraw window comes from a
SwiftUI `WindowGroup`, and SwiftUI already sets its own object as the
window's delegate and relies on its messages (`windowWillClose(_:)` among
them) to manage the scene, which also feeds the session
([0010](0010-session-restore-on-by-default-in-a-separate-restore-window-group.md)).
SwiftUI on macOS 13 has no modifier for vetoing a window close.

## Decision

`WindowCloseGuard` (`Helpers/WindowCloseGuard.swift`) replaces the window's
delegate with itself, keeping SwiftUI's as `original`:

- `windowShouldClose(_:)` asks a closure first, then the original delegate.
- `windowWillClose(_:)` forwards to the original, then hands the window
  its original delegate back and drops the guard.
- Every other delegate message goes to the original through
  `responds(to:)` and `forwardingTarget(for:)`, so SwiftUI sees what it
  saw before.
- The window keeps the guard alive (associated object). Installing it
  again wraps the same original, never a guard inside a guard.

`WindowRootView` installs it from `WindowActivationObserver(onAttach:)`.
The closure is `AppState.windowShouldClose(isTerminating:closeWindow:)`:

- No unsaved tabs: close now.
- Unsaved tabs: return `false` and raise the same batch prompt as Close
  All, for the unsaved tabs only (`closeTabsWithCheck(_:then:)`). Once all
  of them are saved or discarded, the continuation closes the window with
  `close()`. Cancel, or a save that fails, leaves the window open.
- Never prompts while quitting (`WindowManager.isTerminating`, set once
  the quit guard has been answered) or for a surplus restore window
  (`closeWindowRequested`). Both close through `close()` anyway, which
  doesn't ask the delegate.

## Alternatives

- **Retarget the close button and replace File > Close.** Pointing the
  close button's target and action at a handler leaves SwiftUI's delegate
  alone, but File > Close (and anything else that calls
  `performClose(_:)`) still closes unguarded, unless the
  `CommandGroupPlacement.saveItem` group is replaced too, which drops the
  system's Close and Close All items and their translations.
- **Subclass or swizzle `NSWindow`.** SwiftUI creates the windows, so this
  means changing the class at runtime: more invasive than a delegate.
- **Save the edits silently on close.** Writes files the user may not want
  written, and differs from the tab and quit prompts.

## Consequences

- A window with unsaved tabs asks before closing, like a tab and like
  quitting. Tests: `WindowCloseGuardTests` (the decision logic and the
  forwarding, on an off-screen `NSWindow`).
- Markraw now sits between AppKit and SwiftUI's window delegate. If a
  SwiftUI update starts reading `window.delegate` as its own type, window
  management could break; if SwiftUI sets the delegate again after attach,
  the guard silently stops asking (and the window closes as before). Check
  window closing, the session saved after a close and session restore
  after a macOS or Xcode update.
- The guard holds SwiftUI's delegate strongly while installed. AppKit
  caches which messages a delegate responds to and registers it for the
  window's notifications when it's set, so if the original were weak and
  went away first, a forwarded message such as `windowDidResize(_:)` would
  find no target and raise an unrecognized-selector exception. At
  `windowWillClose(_:)` the guard forwards the message, gives the window
  its original delegate back and drops itself, which also breaks the
  window → guard → original reference cycle.
- Only the main windows (`WindowGroup` "main" and "restore") get the
  guard; Settings, Help and About keep their own delegates.
