# 0005. Mermaid and KaTeX are vendored and lazy-loaded

- Status: accepted
- Date: 2026-11-10

## Context

GitHub renders Mermaid diagrams and math, and Markraw should render the
same documents. Mermaid 11 and KaTeX 0.16 together are about 4.1 MB of
JavaScript, CSS and fonts (`mermaid.min.js` alone is 3.6 MB), while most
documents use neither. The preview
and QuickLook must work offline, and QuickLook may not touch the network
at all ([0002](0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md)).

## Decision

- The libraries are **vendored** in `Markraw/Resources/vendor/`:
  `mermaid.min.js`, `katex/katex.min.{js,css}` and KaTeX's `.woff2`
  fonts. `make vendor` (`scripts/vendor-libs.sh`) downloads pinned npm
  versions, checks each tarball's sha256 and writes `VERSIONS` and
  `LICENSES`; the folder isn't edited by hand. Both are MIT.
- The folder is a folder reference in both the app and QuickLook targets,
  so KaTeX's CSS finds its `fonts/` folder.
- They're **lazy-loaded**: `markraw-render.js` emits placeholders
  (`.math`, `pre.mermaid`) while parsing, and `MarkrawRender.render(root)`
  loads KaTeX or Mermaid only when the document has math or a diagram. The
  app loads them from `markraw-preview://assets/…`; QuickLook from its
  bundle's `vendor/` folder.
- **HTML export** inlines only what a document uses
  (`StandaloneLibraries`, with KaTeX fonts as `data:` URIs), so a plain
  document's export carries no library code.
- Mermaid runs with `securityLevel: 'strict'`.

## Alternatives

- **Load them from a CDN**: breaks offline use, leaks which documents have
  diagrams, and QuickLook can't reach the network.
- **Inline them into every page**: about 4 MB on every preview and export of
  documents that don't need them.
- **Render in Swift**: no native Mermaid renderer, and math layout would
  diverge from what GitHub shows.

## Consequences

- The app grows by about 8 MB: the 4.1 MB `vendor/` folder ships twice,
  once in the app and once in the QuickLook extension, since each target
  has it as a folder reference.
- Upgrading a library is `make vendor` with a new pin, then the tests.
  `HTMLRendererTests.testInlinedLibrariesCannotCloseTheirElements` and
  `MermaidMathRenderTests.testStandaloneExportRendersWithoutAssetsHost`
  catch inlined code that breaks the export page, such as a `<!--` that
  lands inside a `/u` regex.
- Mermaid's bundle sets the minimum macOS version
  ([0008](0008-macos-13-3-is-the-minimum.md)).
