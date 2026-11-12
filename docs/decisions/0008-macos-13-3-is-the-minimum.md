# 0008. macOS 13.3 is the minimum

- Status: accepted
- Date: 2026-11-10

## Context

The vendored Mermaid 11 bundle
([0005](0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md)) uses
ES2022 class static blocks. WebKit parses them from Safari 16.4, which is
macOS 13.3. On macOS 13.0–13.2 diagrams would never render.

## Decision

`MACOSX_DEPLOYMENT_TARGET` is 13.3 in all three targets (`project.yml`).
JavaScript in the page and in `markraw-render.js` uses no syntax newer
than Safari 16.4's WebKit, since a syntax error there takes down the whole
page.

## Alternatives

- **Keep 13.0 and leave diagrams broken there**: a feature that silently
  doesn't work on some supported systems.
- **Transpile Mermaid to older JavaScript**: a build step and a patched
  library to maintain, for three point releases of macOS 13.

## Consequences

- Users on macOS 13.0–13.2 must update macOS; the upgrade notes for the
  first public release have to say so.
- Don't lower the deployment target while Mermaid needs this syntax.
