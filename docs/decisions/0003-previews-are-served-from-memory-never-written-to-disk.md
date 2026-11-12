# 0003. Previews are served from memory, never written to disk

- Status: accepted
- Date: 2026-10-15

## Context

The preview and PDF export wrote a hidden `.markraw-preview-<uuid>.html`
page next to the document so `WKWebView.loadFileURL` could resolve its
relative images. Those files showed up in `git status` and sync tools,
were left behind after a crash, and broke previews in read-only folders.

## Decision

Each preview web view has a `PreviewSchemeHandler` (a
`WKURLSchemeHandler`) for the custom `markraw-preview:` scheme, and
Markraw writes nothing next to the user's documents.

- The `local` host serves the page from memory at
  `markraw-preview://local/<absolute path of the .md>`. The URL mirrors
  the file system, so relative images and links resolve against the
  document's folder as they would with `file:`.
- Other `local` requests (images) are read from disk only inside the
  readable root
  ([0004](0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md)).
- The `assets` host serves a fixed allowlist of bundled libraries
  ([0005](0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md)).
- Link clicks map `markraw-preview:` URLs back to `file:` URLs before
  routing them.
- PDF export loads its off-screen page through the same handler.
- `FileScanner` keeps hiding `.markraw-` files, the leftovers of older
  versions, even when "show all files" is on.

## Alternatives

- **Keep the page next to the document, with better cleanup**: the
  earlier fix (unique names, full cleanup); the files still appeared while
  open, survived crashes and failed in read-only folders.
- **A page in a private temp folder**: relative images would no longer
  resolve against the document's folder without rewriting every path.

## Consequences

- Nothing appears in users' folders, git status or sync tools, and
  read-only folders preview normally.
- The handler is the one place that decides what a page may read, so its
  access rules are unit-tested (`PreviewSchemeHandlerTests`) and exercised
  in a real web view (`PreviewSchemeRenderTests`).
- HTML export doesn't use the scheme: it inlines images as `data:` URIs.
