# 0017. Every window applies the app theme through its NSWindow appearance and a rebuild

- Status: accepted
- Date: 2026-11-14

## Context

The app theme (Settings → Appearance → App Theme: Auto, Light, Dark) is
applied per window. The main windows set `NSWindow.appearance` themselves
(`WindowAppearanceSetter`) and rebuild their content when the theme or the
system appearance changes, since `.preferredColorScheme` reaches the
window late and `.preferredColorScheme(nil)` doesn't undo an earlier
explicit scheme. The Settings window used only `.preferredColorScheme`,
nil for Auto. After a switch its chrome took the new theme while the
unselected theme cards kept the previous one: they're filled with a
dynamic AppKit color (`Color(.controlBackgroundColor)`), and a view whose
inputs didn't change isn't redrawn, so it keeps the color resolved under
the old appearance. Help and About read the theme once, when they open.

## Decision

Every window applies the theme with one modifier, `.themedWindowContent()`
(`Helpers/WindowAppearance.swift`), used by the main windows, Settings,
Help and About. It:

- sets the window's `NSAppearance` synchronously (`WindowAppearanceSetter`,
  nil for Auto, from `AppTheme.appearanceName`);
- requests an explicit color scheme, resolved against the system
  appearance under Auto (`AppTheme.resolvedColorScheme`);
- keys the content's identity on the theme and the system appearance
  (`AppTheme.contentIdentity`), so every switch rebuilds the content.

State that must survive a switch lives above the modifier: Settings keeps
its selected tab in `SettingsView`, outside the rebuilt `TabView`. Only
the main windows pin the titlebar separator line (`pinsTitlebarSeparator`).

## Alternatives

- Keep `.preferredColorScheme` alone in Settings and find the views that
  keep stale colors one by one: any new view with a dynamic AppKit color
  could bring the bug back.
- Set `NSApp.appearance` once for the whole app: it would also change the
  system-appearance reading Auto depends on (`NSApp.effectiveAppearance`),
  and the PDF renderer's off-screen web view sets its own appearance.

## Consequences

- A theme switch rebuilds each window's content, so view state below the
  modifier (scroll positions, `@State`) resets; keep what must survive
  above it.
- A window hosted outside the scenes (an `NSHostingView`) needs
  `.defaultAppStorage(LaunchMode.defaults)` above the modifier, which
  reads `appTheme` with `@AppStorage`.
- `ThemeSwitchTests` covers the mapping and the identity key.
