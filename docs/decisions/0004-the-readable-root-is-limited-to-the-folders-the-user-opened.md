# 0004. The readable root is limited to the folders the user opened

- Status: accepted
- Date: 2026-11-04

## Context

The preview serves local images through `PreviewSchemeHandler`
([0003](0003-previews-are-served-from-memory-never-written-to-disk.md)).
At first it served them only from the document's own folder, so a README
that references `../../docs/img.png` showed a broken image. But the page
CSP allows inline scripts and `https:` images: whatever a page can read,
a document's script could send out in an image URL. How far a preview may
read is a privacy boundary.

## Decision

A preview reads local files only inside its **readable root**,
`AppState.previewReadableRoot(for:)`:

- the outermost open sidebar folder that contains the document, or
- the document's own folder, for a standalone file.

`PreviewSchemeHandler.resolve(requestPath:pagePath:readableRoot:)`
compares path components (not string prefixes, so `/a/bc` isn't inside
`/a/b`) after standardizing the path and resolving symlinks, so neither
`..` nor a symlink can escape the root. PDF export uses the same root.

The root is never wider than a folder the user explicitly opened.

## Alternatives

- **The document's folder only**: the earlier rule; it breaks
  parent-relative images, common in repositories.
- **The whole disk, or the user's home**: any document could read and send
  out files the user never opened in Markraw.

## Consequences

- A repository opened as a folder renders images anywhere inside it.
- A standalone file can't show `../` images.
- HTML export inlines images through `ImageInliner`, which isn't confined
  to the root: the user chose to export that document.
