# Rendering

Markraw renders GitHub Flavored Markdown plus the extras GitHub supports: diagrams, math, alerts and front matter. The [`samples/`](../../samples/) folder has a document for each kind of content.

## Diagrams and Math

Markraw renders [Mermaid](https://mermaid.js.org) diagrams and LaTeX math with the same syntax as GitHub — in the preview, split mode, PDF and HTML export, and QuickLook. Everything is bundled, so it works offline.

**Diagrams** — a fenced code block with the `mermaid` language:

````markdown
```mermaid
graph TD
  A[Start] --> B{Works?}
  B -->|Yes| C[Ship it]
```
````

A diagram with a syntax error shows an inline error box with Mermaid's message. Diagrams follow the light/dark Markdown theme.

**Math** (rendered with [KaTeX](https://katex.org)):

| Syntax | Renders as |
|---|---|
| `$E = mc^2$` | inline math |
| `` $`a $ b`$ `` | inline math whose TeX contains a `$` |
| `$$` on its own lines around TeX | a display (centered) equation |
| a ` ```math ` fenced block | a display equation |

So that prices stay text, inline `$…$` follows GitHub's rules: the opening `$` can't be followed by a space, and the closing `$` can't be preceded by a space or followed by a digit. `costs $5 and $10` renders as plain text, and `\$` is always a literal dollar sign. In-file search finds words inside formulas once and skips text inside diagrams.

## Alerts

GitHub's alert blockquotes render as colored callouts with an icon and a title — in the preview, split mode, PDF and HTML export, and QuickLook:

```markdown
> [!NOTE]
> Useful information that users should know, even when skimming.

> [!TIP]
> Helpful advice for doing things better or more easily.

> [!IMPORTANT]
> Key information users need to know to achieve their goal.

> [!WARNING]
> Urgent info that needs immediate user attention to avoid problems.

> [!CAUTION]
> Advises about risks or negative outcomes of certain actions.
```

The rules match GitHub's: the marker must be alone on the first line of the blockquote, its type is case-insensitive (`[!note]` works), and the alert needs some content after it. An unknown type, text after the marker on the same line, or an alert nested inside another blockquote or a list stays a plain blockquote. Titles are shown in English ("Note", "Tip", …), as on GitHub, and the colors follow the light/dark Markdown theme.

## Front Matter

A YAML block at the very top of a file, between two `---` lines, is shown as a metadata table above the document instead of as raw text:

```markdown
---
title: My note
tags: [swift, macos]
---
```

Markraw understands a small subset of YAML: `key: value` pairs, inline lists (`[a, b]`), block lists (one `- item` per line), and folded (`>`) and literal (`|`) blocks of text. More structured YAML, such as nested maps, is shown as-is. The block can also end with `...` instead of `---`. Headings inside front matter don't appear in the table of contents.

## Images

- **Local images** — relative paths resolve against the document's folder, as on GitHub. An image may live anywhere inside the folder you opened in the sidebar (for example `../../docs/img.png` from a README deep in a repo); a file opened on its own can use images from its own folder.
- **Remote images** embedded in a document load over `https://` only — plaintext `http://` images are blocked and show a placeholder.
- In [QuickLook](quicklook.md), remote images are never loaded.
