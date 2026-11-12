# 0006. CSP: inline scripts and the assets host, never unsafe-eval

- Status: accepted
- Date: 2026-11-10

## Context

The rendered page is built from untrusted Markdown, which may contain raw
HTML. The page needs inline scripts of its own (marked, highlight.js,
`markraw-render.js`, the search and link handlers), and from 1.10 it loads
Mermaid and KaTeX from the scheme handler's `assets` host
([0005](0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md)). The
app is unsandboxed
([0002](0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md)),
so the CSP is what stops a document from loading code or sending data out.

## Decision

The app's page (`HTMLRenderer`) has a CSP `<meta>` tag with
`default-src 'none'`, and:

- `script-src` and `style-src`: `'unsafe-inline'` plus
  `markraw-preview://assets` only. Never the `local` host, nor
  `markraw-preview:` as a whole, which would let a document run scripts
  from the user's folders.
- Never `'unsafe-eval'`; Mermaid 11 and KaTeX run without it, and
  `HTMLRendererTests` asserts it stays out.
- `img-src` and `font-src`: `markraw-preview:`, `file:`, `data:` and
  `https:`. Never plain `http:`.
- `connect-src 'none'` and `base-uri 'none'`.

The `assets` host serves only an allowlist of bundled files, resolved in
the pure, unit-tested `PreviewSchemeHandler.resolve(host:…)`, which denies
`..` and unknown names. Only `.woff2` responses carry
`Access-Control-Allow-Origin: *`, because KaTeX's `@font-face` loads them
cross-origin; never a `local` response.

Every string interpolated into the page's JavaScript goes through
`JSEscape`.

QuickLook's page (`QuickLookHTML`) has its own, stricter-network CSP:
scripts and styles from `'self'`, `'unsafe-inline'` and `file:` (its
bundle, read through the sandbox), images and fonts from `file:` and
`data:` only.

## Alternatives

- **Nonces or hashes instead of `'unsafe-inline'`**: the page's own
  scripts are generated inline with the document, and `markraw-render.js`
  injects `<script>` and stylesheet `<link>` elements at runtime, so every one would need a
  nonce or hash kept in step with the CSP.
- **Allow `'unsafe-eval'`**: Mermaid and KaTeX don't need it, and it
  turns any injected string into code.

## Consequences

- The document is inserted with `innerHTML`, so `<script>` elements in its
  raw HTML never run; what `'unsafe-inline'` lets a document do is run
  inline event handlers (`<img onerror=…>`). Those can't load code from the
  user's folders, fetch, or post to a server, but `https:` images remain a
  way to send data out, which is why the readable root
  ([0004](0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md))
  stays narrow.
- A library upgrade that starts needing `eval` fails the tests instead of
  quietly widening the policy.
