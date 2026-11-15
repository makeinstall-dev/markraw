# Plan: paginated PDF export with page breaks and options

**File → Export as PDF…** exports through WebKit's print operation onto A4 or US Letter pages, with break rules, a page-break line for documents, and options in its save panel (light theme, paper size, margins, page numbers). The design and its reasons are in [0018](../decisions/0018-pdf-export-uses-webkit-s-print-operation-in-light-themes-only.md); `AGENTS.md` (Key Patterns, **PDF export**) describes the code.

**Status:** in progress. The feature, its tests and its docs are written; the items below are left.

## Left to do

- [x] **Run `make ui-test TESTS=PDFExportUITests`** (2026-11-14): all four tests pass on macOS 26.5, unchanged from how they were written.
- [x] **Screenshots** (2026-11-14), in one `make screenshots` run:
  - Retake `docs/screenshots/settings-appearance-light.png`: the caption under **Export Theme** changed.
  - List `samples/page-breaks.md`. The website fails on a link to a sample with no gallery entry, and a gallery entry needs a screenshot, so the sample isn't linked yet. Add a `testSamplePageBreaks` to `MarkrawScreenshots/ScreenshotTests.swift`, `sample-page-breaks-light` to `SHOTS` in `scripts/screenshots.sh`, the sample to `website/data/gallery.toml` and `docs/screenshots.md`, then its row in `samples/README.md` and a link from the "Exporting to PDF" section of `samples/long-document.md`.
- [ ] **Run an export on macOS 13.3 to 15.** Everything was measured on macOS 26.5. Check page size, the break line, backgrounds of code blocks and that the print operation finishes with the hidden window.
- [x] **Check that table header rows repeat** on each page of a long table (2026-11-14): they don't. WebKit's print operation draws a table's header row on its first page only, even for a bare HTML table without GitHub's CSS or the print rules (measured with the print operation the export uses: a 4-page table, header text on page 1 only). The print rules keep `thead { display: table-header-group }`, so a standalone HTML export printed from Chrome or Firefox does repeat it. A fix for PDF export is under *Decide later*.
- [x] **Translations review** (2026-11-14): every string of both catalogs was reviewed against where it's used and each language's macOS terms (`dd2d10e` to `97cfb0d`), the margin names included. No native speaker has read them; a native reader's correction is still welcome.

## Decide later

Not built, and each would be a field of `PDFExportOptions`, a control in `PDFExportOptionsView` and a `SettingsStore` key:

- Orientation, and scaling the whole page, images included (`NSPrintInfo.scalingFactor`, measured at 1 only).
- Starting each top-level heading on a new page (`h1 { break-before: page }`).
- PDF properties (title, author) from the file name or front matter.
- Bookmarks from the headings (a PDFKit outline built from the table of contents).
- A shorter page-break marker than the raw HTML line, handled in `markraw-render.js`.
- Repeating a long table's header row on each page in PDF export, which WebKit's print doesn't do: `keepTogetherScript` would split the table into one table per page, each with a copy of the `thead`. It needs the print layout's page breaks, which differ from the screen layout the script can measure.
- A screenshot of the export window's options for the guide. A save panel is a system window, which the UI tests may not be able to capture.

Delete this plan when the first list is done.
