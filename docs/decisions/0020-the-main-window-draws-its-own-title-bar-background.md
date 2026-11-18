# 0020. The main window draws its own title bar background

- Status: accepted
- Date: 2026-11-18

## Context

After a while the main window's title bar lost the line under it, and the
band above the sidebar took the sidebar's gray. An earlier fix set
`NSWindow.titlebarSeparatorStyle = .line` from `WindowAppearanceSetter`
(`pinsTitlebarSeparator`, mentioned in
[0017](0017-every-window-applies-the-app-theme-through-its-nswindow-appearance-and-a-rebuild.md));
the bug stayed.

What a probe in the UI-test build found on macOS 26.5 (the window's view
hierarchy and pixels, recorded after each action):

- AppKit draws the title bar's background and its bottom line as one view,
  an `NSScrollPocket` inside `NSTitlebarBackgroundView`. It is there at
  launch.
- A window resize can remove it. In each of five launches a
  `setFrame(_:display:)` removed it: the first resize in two of them, the
  third in the other three. Dragging the window's edges three times in one
  more launch didn't. Why AppKit removes it on one resize and keeps it on
  another isn't known; no scroll view of the window touches the title bar
  (the sidebar's list sits under the filter field, and the preview is a
  `WKWebView`).
- Without that view the title bar is transparent. The columns'
  backgrounds, which extend under it, show through: white above the
  activity bar and the tab bar, the sidebar's gray above the sidebar. The
  line is gone across the window.
- Once removed it didn't come back: not on later resizes, moves or full
  screen, not by setting `titlebarSeparatorStyle` again (to `.line`, or
  through `.automatic`, `.none` or `.shadow`), and
  `.toolbarBackground(.visible, for: .windowToolbar)` neither kept it nor
  restored it. `titlebarSeparatorStyle` kept reading `.line` throughout.
- Before the first resize, none of these removed it: scrolling the sidebar
  or the table of contents, posted wake, screen-parameter, screen-change
  and backing-change notifications, moving the window to a display with
  another backing scale and back at the same size, switching the sidebar
  panel, hiding and showing the sidebar.

A display change resizes or moves windows, which fits the reports ("after
some time", after unplugging a monitor).

## Decision

The main window doesn't show the system's title bar background and draws
its own. `TitleBarBackground` (`Helpers/WindowAppearance.swift`, applied by
`MainView` as `.titleBarBackground()`):

- hides the system's with `.toolbarBackground(.hidden, for:
  .windowToolbar)`, so there is one state instead of two;
- overlays, in the top safe area (the title bar's height, from a
  `GeometryReader`), `NSColor.windowBackgroundColor` with a `Divider` on
  its bottom edge, where the system's line was. It takes no clicks and is
  hidden from accessibility.

`WindowAppearanceSetter` no longer sets `titlebarSeparatorStyle`, and
`pinsTitlebarSeparator` is gone.

## Alternatives

- **Pin `titlebarSeparatorStyle` to `.line`** (the earlier fix), or set it
  again after each resize: the property keeps its value while the view
  that draws the line is removed, and setting it doesn't bring the view
  back.
- **`.toolbarBackground(.visible, for: .windowToolbar)`**: didn't keep the
  system's background through a resize.
- **Keep the system's background and draw ours under it**: looks the same
  in both states too, but leaves two states to check on every macOS
  update.

## Consequences

- The title bar looks the same whether or not AppKit has its background
  view: the window's background color, with a line under it, in light and
  dark, windowed and full screen. In a dark window this replaces the
  system's translucent title bar, which had no visible line.
- The title bar's color and line are now Markraw's. If a macOS update
  changes the system's title bar (height, material, line), the main window
  keeps this look until `TitleBarBackground` is updated. Settings, Help
  and About keep the system's title bar; they have no toolbar over
  content of another color.
- `TitleBarUITests` (`make ui-test TESTS=TitleBarUITests`) resizes the
  window by dragging its edges, in a light and a dark app, and checks on
  screenshots that the band above the sidebar has the title bar's color
  and that the line is there above the sidebar and above the tab bar. It
  checks Markraw's drawing; it can't make AppKit remove its view on demand.
