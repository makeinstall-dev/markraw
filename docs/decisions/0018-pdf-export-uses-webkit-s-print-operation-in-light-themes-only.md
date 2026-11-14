# 0018. PDF export uses WebKit's print operation, in light themes only

- Status: accepted
- Date: 2026-11-14

## Context

PDF export called `WKWebView.createPDF`, which captures the laid-out page.
It never uses print layout, so CSS break rules had no effect: a long
document came out as pages 980 pt wide and up to 14400 pt tall (the PDF
page-size limit), cut wherever that limit fell. `AGENTS.md` said not to
reimplement page breaks in PDF export and pointed to HTML export, printed
from a browser, for paginated output.

Measured on macOS 26.5 with the app's own page:

- `WKWebView.printOperation(with:)`, saving to a file with no panels,
  paginates onto real pages, keeps the text selectable and keeps links.
- It honors `break-before`/`break-after: page` and `break-inside: avoid`.
  It ignores `break-after: avoid`, `break-inside: avoid` on table rows and
  cells, `@page { size }`, CSS margin boxes and the print info's
  header-and-footer flag.
- It runs with the web view off-screen when the operation is modal for a
  window, which can stay hidden. The synchronous `run()` never returns.
- Backgrounds print only with `WKPreferences.shouldPrintBackgrounds`
  (macOS 13.3, the minimum, [0008](0008-macos-13-3-is-the-minimum.md)).
- Only the content box is painted: with a dark theme the page margins
  stay white.

## Decision

`LiveWebViewPDFRenderer` (`Services/PDFRenderer.swift`) exports through
the print operation:

- **Pages.** Paper size (A4 or US Letter) and margins (36, 54 or 72 pt)
  are set on `NSPrintInfo`, from `PDFExportOptions`.
- **Break rules** are an `@media print` block in `HTMLRenderer.page`, so a
  standalone HTML export printed from a browser gets them too.
- **Headings.** Before printing, the renderer runs `keepTogetherScript` in
  its own web view: each top-level heading, the headings right after it
  and the next block move into a `div.keep-together` with
  `break-inside: avoid`. The same script wraps each table cell's content
  that way, which keeps a row on one page. The preview's DOM is never
  changed.
- **Page breaks in a document** are raw HTML
  (`<div style="page-break-after: always"></div>`); the parser has no
  marker of its own.
- **Light themes only.** PDF export offers `PDFExportOptions.lightThemes`
  (the `MarkdownTheme` cases whose colors aren't dark, `.auto` left out),
  and `AppState.exportToPDF` replaces any other theme with GitHub Light.
  `ExportTheme` (Settings → Appearance) applies to HTML export only.
- **Text size** is an option (9 to 16 pt, 12 by default), passed to
  `HTMLRenderer.page` as its font size. In print layout a CSS pixel is a
  point, so the preview's font size (16 by default) made text too large
  for a page.
- **Options** (theme, paper size, margins, text size, page numbers) are an accessory
  view of the export's save panel (`PDFExportOptionsView`), stored by
  `SettingsStore.pdfExportOptions`. `DialogService.choosePDFSaveURL`
  returns them with the destination.
- **Page numbers** are a second pass (`PDFPageNumbers`): each page is
  redrawn into a new PDF with "n / total" in the bottom margin, and the
  link annotations, which redrawing drops, are copied over. Without page
  numbers the print operation's output is used unchanged.
- **Temporary file.** The print operation can only save to a URL. It
  saves to `markraw-export-<uuid>.pdf` in the user's temporary directory;
  the renderer reads it and deletes it, and `AppState` writes the bytes
  through `FileSystemClient` as before. Nothing is written next to the
  document, which is what
  [0003](0003-previews-are-served-from-memory-never-written-to-disk.md)
  is about.

## Alternatives

- **Slicing `createPDF` by rectangle**, with break positions computed in
  JavaScript: a pagination engine of our own, and it cuts through lines of
  text unless every line box is measured.
- **Paged.js**: a large vendored dependency for what WebKit's print layout
  already does.
- **Dark themes, with the margins filled in the second pass.** It worked in
  a test, but every export would then go through the redraw, and a dark
  page is a poor fit for something printed. Left out; HTML export still
  takes any theme.
- **A separate options dialog before the save panel**: one more step in
  every export for options that rarely change.
- **`@page` margins in CSS**: honored on macOS 26.5, but unverified on
  older WebKit, and `@page { size }` is ignored, so both come from
  `NSPrintInfo`.

## Consequences

- A PDF's width no longer follows the Content Width setting; the text
  fills the page between its margins.
- A dark Markdown theme exports to PDF as GitHub Light until the user
  picks another light theme in the save panel.
- The export depends on WebKit's print layout. It was measured on macOS
  26.5 only; 13.3 to 15 are unverified.
- `PreviewSchemeRenderTests` covers page size, margins, text size, the
  break marker, a heading staying with its block, code blocks and table
  rows kept whole, links with and without page numbers, and the temporary
  file's removal; they run the real print operation in the test
  host.
- A new option is a field of `PDFExportOptions`, a control in
  `PDFExportOptionsView`, a `SettingsStore` key and its strings in all
  languages.
