# 0016. The website has a theme switch over the system appearance

- Status: accepted
- Date: 2026-11-12

## Context

[0014](0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md) set the
website's light and dark to follow the system's appearance, as the app does,
with no way to choose. A visitor whose Mac is in one mode but who prefers
reading the site in the other had no option. This record changes only that
point of 0014; the rest of it stands.

## Decision

The header has a theme toggle, one button that switches between light and
dark (a moon in the light theme, a sun in the dark one). Until it's clicked,
the site follows the system's appearance as before.

- **Where the choice lives:** `localStorage` (key `theme`), in the visitor's
  browser only. A fixed theme sets `<html data-theme="light|dark">` and the
  `color-scheme` meta. A click that lands on the system's own theme removes
  the saved choice instead, so the site follows the system again.
- **No flash:** `head/theme.html`, an inline script before the stylesheet,
  applies a saved choice before the page is drawn, and fixes each
  screenshot's dark `<source>` as the parser adds it, so the other theme's
  screenshot never shows. `layout/theme.html` runs the toggle, and applies a
  choice made in another tab (the `storage` event).
- **CSS:** `main.css` defines Tailwind custom variants `dark` and `light`
  that match either a fixed `data-theme` or, with none, the
  `prefers-color-scheme` query. Every theme-dependent rule, `chroma.css`
  included, is written once inside one of them.
- **Screenshots** pick their dark file with `<source media>`; a fixed theme
  rewrites that query (`all` or `not all`). **Mermaid** redraws on the
  toggle's `themechange` event as well as on a system change.
- **Without scripts** the toggle stays hidden and the system decides, as
  before.

## Alternatives

- **Keep following the system only:** simplest, and matches the app, but
  leaves no choice to a visitor who wants the other theme.
- **Three buttons (Light, Dark, Auto):** an explicit way back to the system
  setting, but three controls in the header for a choice most visitors never
  make. Clicking back to the system's theme does the same here.
- **A button that cycles through Light, Dark and Auto:** keeps Auto in one
  button, but the next state isn't visible without clicking.
- **CSS `light-dark()` colors:** one value per color, but it needs Safari
  17.5, newer than the macOS 13.3 the app supports
  ([0008](0008-macos-13-3-is-the-minimum.md)).

## Consequences

- A new theme-dependent rule goes inside `@variant dark { … }` (or
  `light`), never a bare `prefers-color-scheme` query, or a fixed theme
  won't reach it.
- A new image with a dark version uses the screenshot component, or its
  `<source>` needs `data-dark-shot` for the toggle to reach it.
- With a saved theme opposite the system's, the browser's preload scanner,
  which reads the HTML before any script runs, may also download the hero
  screenshot in the system's theme: one extra image on such a page load,
  never shown. Lazy-loaded screenshots aren't affected.
- A fixed theme stays on that device while the system's appearance matches
  the other theme; the visitor gets back to following the system by
  clicking to the system's theme, or by clearing the site's data.
