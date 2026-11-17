# Export

You can save the file you're viewing as a PDF, or as a single web page that opens in any browser. Both commands are in the **File** menu:

- **Export as PDF...** (`Cmd + Option + P`) saves the whole document as a PDF split into pages. It doesn't depend on where you've scrolled to, and search highlights aren't included.
- **Export as HTML...** saves a web page (an HTML file). The document's images are stored inside the file, so it looks the same wherever you open it, and you can print it from a browser. A document with diagrams or math also gets what's needed to draw them, which adds about 3 MB for diagrams and 0.6 MB for math.

## PDF options

When you choose **Export as PDF...**, the window that asks where to save the file also has the PDF's options:

| Option | Choices | What it changes |
|---|---|---|
| **Theme** | The light Markdown themes: GitHub Light, Solarized Light, One Light, Catppuccin Latte, Gruvbox Light, Everforest Light, Ayu Light | The colors of the PDF. It starts on the Markdown theme you're using if that's a light one, and on GitHub Light otherwise |
| **Paper Size** | A4, US Letter | The size of each page. It starts on your Mac's default paper size |
| **Margins** | Narrow, Normal, Wide | The empty space around the text: 1.3 cm (half an inch), 1.9 cm (three quarters of an inch) or 2.5 cm (one inch) on every side |
| **Text Size** | 9 to 16 pt | The size of the body text. Headings and code change with it. It starts at 12 pt |
| **Page Numbers** | On or off | Adds the page number and the number of pages, such as "2 / 8", at the bottom of every page |

Markraw remembers what you chose for the next export.

PDF export uses light themes only. A PDF is made of pages with margins, and a dark theme would leave those margins white.

The PDF's text fills the page between the margins, so the **Content Width** setting doesn't apply to it. Its text size is the one you choose here, whatever the preview's text size is.

## Where pages break

Markraw keeps these on one page when they fit:

- a code block, a table row, an image, a diagram, a math block, a quote, an alert and a list item
- a heading and the paragraph or block right after it, so a heading is never the last thing on a page

Something taller than a page, such as a long table or a long code block, continues on the next page. Long lines of code wrap to the next line.

### Starting a new page

To start a new page at a point you choose, put this line on its own in the document, with an empty line before and after it:

```html
<div style="page-break-after: always"></div>
```

It doesn't show in the preview. It also works when you print an exported HTML file from a browser, and other Markdown apps and GitHub ignore it or treat it the same way.

## HTML theme

**Export as HTML...** uses the **Export Theme** setting in [Settings > Appearance](settings.md#appearance), which either follows the Markdown theme you're using or always uses one theme you choose.
