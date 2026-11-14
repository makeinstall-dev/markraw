# Page breaks

**File → Export as PDF…** splits a document into A4 or US Letter pages. This file shows how to choose where a page ends. Export it as a PDF to see the result: the preview shows no page breaks.

## Starting a new page

A line of HTML starts a new page. Put it on its own, with an empty line before and after it:

```html
<div style="page-break-after: always"></div>
```

The next section starts on page 2, because that line comes right before it.

<div style="page-break-after: always"></div>

## What stays together

Markraw keeps a block on one page when it fits: a code block, a table row, an image, a diagram, a math block, a quote, an alert and a list item.

```swift
struct Page {
    let number: Int
    let total: Int

    var label: String { "\(number) / \(total)" }
}
```

| Option | Choices |
|---|---|
| Theme | The light Markdown themes |
| Paper Size | A4, US Letter |
| Margins | Narrow, Normal, Wide |
| Text Size | 9 to 16 pt |
| Page Numbers | On or off |

> [!NOTE]
> A block taller than a page, such as a long table, continues on the next page.

### Headings

A heading stays with the paragraph or block after it, so a heading is never the last thing on a page.

<div style="page-break-after: always"></div>

## A third page

The line before this heading starts page 3. Turn on **Page Numbers** in the export window to number the pages.
